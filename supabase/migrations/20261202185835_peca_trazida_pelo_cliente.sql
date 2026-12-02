-- Peça trazida pelo cliente: o item continua no orçamento, para constar na
-- OS, mas o valor dele não entra no total.

-- 1. A marca. Só peça pode ser trazida pelo cliente.
alter table public.itens_os
  add column trazida_pelo_cliente boolean not null default false;

alter table public.itens_os
  add constraint itens_os_trazida_so_peca
  check (not trazida_pelo_cliente or tipo = 'peca');

grant update (trazida_pelo_cliente) on public.itens_os to authenticated;

-- 2. O subtotal ignora as peças trazidas pelo cliente. É este o único lugar
--    que soma os itens: o desconto em % também passa a valer só sobre o que
--    é cobrado.
create or replace function public.aplicar_desconto_os()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_subtotal numeric(12,2);
begin
  v_subtotal := coalesce((select sum(i.quantidade * i.valor_unitario)
                          from public.itens_os i
                          where i.os_id = new.id
                            and not i.trazida_pelo_cliente), 0);

  if new.desconto_percentual is not null then
    new.desconto := round(v_subtotal * new.desconto_percentual / 100, 2);
  end if;

  new.valor_total := greatest(v_subtotal - new.desconto, 0);
  return new;
end;
$$;

-- 3. O detalhe da OS passa a devolver a marca em cada item.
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
