-- Guarda o valor do "Orçamento inicial" depois que ele sai da OS.
-- Antes, quando entrava o primeiro item de verdade, a estimativa sumia sem
-- deixar rastro. Agora o valor e o momento da troca ficam gravados na OS.

alter table public.ordens_servico
  add column estimativa_inicial numeric(12,2) check (estimativa_inicial >= 0),
  add column estimativa_substituida_em timestamptz;

-- Sem "grant update": só o trigger abaixo grava essas colunas.

-- O trigger agora é security definer, para poder gravar nessas colunas.
-- Continua restrito à OS do item que acabou de ser inserido (e o insert já
-- passou pelo RLS: só entra item em OS aberta da própria empresa).
-- "create or replace" mantém o revoke que a função já tinha.
create or replace function public.remover_estimativa_os()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_valor numeric;
begin
  if not new.estimativa then
    with apagadas as (
      delete from public.itens_os
       where os_id = new.os_id
         and estimativa
      returning quantidade * valor_unitario as valor
    )
    select round(sum(valor), 2) into v_valor from apagadas;

    if v_valor is not null then
      update public.ordens_servico
         set estimativa_inicial = v_valor,
             estimativa_substituida_em = now()
       where id = new.os_id;
    end if;
  end if;

  return null;
end;
$$;

-- O detalhe da OS passa a devolver a estimativa que foi substituída.
create or replace function public.detalhe_os(p_os_id uuid)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'id',                  o.id,
    'numero',              o.numero,
    'status',              o.status,
    'equipamento',         o.equipamento,
    'descricao_problema',  o.descricao_problema,
    'diagnostico',         o.diagnostico,
    'acessorios',          o.acessorios,
    'desconto',            o.desconto,
    'desconto_percentual', o.desconto_percentual,
    'tem_garantia',         o.tem_garantia,
    'estimativa_inicial',       o.estimativa_inicial,
    'estimativa_substituida_em', o.estimativa_substituida_em,
    'valor_total',         o.valor_total,
    'previsao_entrega',    o.previsao_entrega,
    'origem',              o.origem,
    'criado_em',           o.criado_em,
    'entregue_em',         o.entregue_em,
    'criado_por_nome', (
      select m.nome from public.membros m
      where m.usuario_id = o.criado_por
        and m.organizacao_id = o.organizacao_id
    ),
    'cliente', jsonb_build_object(
      'id',       c.id,
      'nome',     c.nome,
      'telefone', c.telefone,
      'email',    c.email,
      'quantidade_os', (
        select count(*) from public.ordens_servico x
        where x.cliente_id = c.id and x.organizacao_id = c.organizacao_id
      )
    ),
    'itens', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id',                   i.id,
          'tipo',                 i.tipo,
          'descricao',            i.descricao,
          'quantidade',           i.quantidade,
          'valor_unitario',       i.valor_unitario,
          'trazida_pelo_cliente', i.trazida_pelo_cliente
        ) order by i.criado_em
      )
      from public.itens_os i
      where i.os_id = o.id
    ), '[]'::jsonb),
    'historico', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'status_anterior',   h.status_anterior,
          'status_novo',       h.status_novo,
          'observacao',        h.observacao,
          'alterado_em',       h.alterado_em,
          'alterado_por_nome', m.nome
        ) order by h.alterado_em desc
      )
      from public.historico_status_os h
      left join public.membros m
        on m.usuario_id = h.alterado_por
       and m.organizacao_id = h.organizacao_id
      where h.os_id = o.id
    ), '[]'::jsonb)
  )
  from public.ordens_servico o
  join public.clientes c
    on c.id = o.cliente_id
   and c.organizacao_id = o.organizacao_id
  where o.id = p_os_id;
$$;
