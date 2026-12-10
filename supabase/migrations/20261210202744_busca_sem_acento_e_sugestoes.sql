-- Busca que ignora acento e sugestões de aparelhos já atendidos.

-- 1. Extensão que tira acentos: unaccent('João') -> 'Joao'
create extension if not exists unaccent with schema extensions;

-- 2. Resumo das OS: nova coluna "busca" (cliente + aparelho, sem acento).
--    Colunas novas só podem entrar no fim da view.
create or replace view public.ordens_servico_resumo
with (security_invoker = true) as
select
  o.id,
  o.organizacao_id,
  o.numero,
  o.status,
  o.equipamento,
  o.descricao_problema,
  o.valor_total,
  o.previsao_entrega,
  o.origem,
  o.criado_em,
  o.atualizado_em,
  o.entregue_em,
  c.id       as cliente_id,
  c.nome     as cliente_nome,
  c.telefone as cliente_telefone,
  (select count(*)::int from public.itens_os i where i.os_id = o.id)
             as quantidade_itens,
  lower(extensions.unaccent(c.nome || ' ' || o.equipamento)) as busca
from public.ordens_servico o
join public.clientes c
  on c.id = o.cliente_id
 and c.organizacao_id = o.organizacao_id;

-- 3. Resumo dos clientes: nova coluna "nome_busca" (nome sem acento).
create or replace view public.clientes_resumo
with (security_invoker = true) as
select
  c.id,
  c.organizacao_id,
  c.nome,
  c.telefone,
  c.email,
  c.documento,
  c.criado_em,
  count(o.id)::int  as quantidade_os,
  max(o.criado_em)  as ultima_os_em,
  lower(extensions.unaccent(c.nome)) as nome_busca
from public.clientes c
left join public.ordens_servico o
  on o.cliente_id = c.id
 and o.organizacao_id = c.organizacao_id
where c.excluido_em is null
group by c.id;

-- 4. Aparelhos já atendidos pela empresa, para o autocompletar.
--    "iPhone 12", "Iphone  12" e "iphone-12" viram uma sugestão só,
--    com a grafia mais usada. O RLS filtra pela empresa de quem chama.
create or replace function public.sugestoes_equipamentos()
returns table (equipamento text, usos bigint)
language sql
stable
security invoker
set search_path = ''
as $$
  with grafias as (
    select
      lower(extensions.unaccent(
        regexp_replace(o.equipamento, '[\s\-]+', '', 'g')
      )) as chave,
      trim(o.equipamento) as nome,
      count(*)            as usos,
      max(o.criado_em)    as ultimo
    from public.ordens_servico o
    group by 1, 2
  ),
  por_chave as (
    select distinct on (chave)
      nome,
      (sum(usos) over (partition by chave))::bigint as total
    from grafias
    order by chave, usos desc, ultimo desc
  )
  select nome, total
  from por_chave
  order by total desc, nome
  limit 300
$$;

revoke execute on function public.sugestoes_equipamentos() from public, anon;
grant execute on function public.sugestoes_equipamentos() to authenticated;
