-- Laudo da OS (base: laudo técnico de assistência autorizada):
-- 1. número de série ou IMEI, que identifica o aparelho numa garantia;
-- 2. estado do aparelho na chegada (riscos, trincas, o que já não funciona),
--    que o cliente confirma no comprovante de entrada;
-- 3. serviço realizado, o texto do laudo de entrega.

alter table public.ordens_servico
  add column numero_serie text
    check (numero_serie is null or char_length(numero_serie) between 3 and 40),
  add column estado_entrada text
    check (estado_entrada is null or char_length(estado_entrada) <= 1000),
  add column servico_realizado text
    check (servico_realizado is null or char_length(servico_realizado) <= 2000);

grant update (numero_serie, estado_entrada, servico_realizado)
  on public.ordens_servico to authenticated;

-- criar_os_digitada ganha os dois campos da chegada. A assinatura muda, então
-- a função antiga sai (senão ficariam duas versões, e o app não saberia qual).
drop function public.criar_os_digitada(
  text, text, uuid, text, text, text, text, numeric, date, text
);

create function public.criar_os_digitada(
  p_equipamento        text,
  p_descricao_problema text,
  p_cliente_id         uuid    default null,
  p_cliente_nome       text    default null,
  p_cliente_telefone   text    default null,
  p_cliente_email      text    default null,
  p_acessorios         text    default null,
  p_valor_estimado     numeric default null,
  p_previsao_entrega   date    default null,
  p_origem             text    default 'manual',
  p_numero_serie       text    default null,
  p_estado_entrada     text    default null
)
returns public.ordens_servico
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_cliente_id uuid := p_cliente_id;
  v_os         public.ordens_servico;
begin
  -- 1. Cliente: o escolhido na busca ou um novo.
  if v_cliente_id is null then
    if nullif(trim(p_cliente_nome), '') is null then
      raise exception 'Informe o cliente da OS';
    end if;

    insert into public.clientes (nome, telefone, email)
    values (
      trim(p_cliente_nome),
      nullif(trim(p_cliente_telefone), ''),
      nullif(trim(p_cliente_email), '')
    )
    returning id into v_cliente_id;
  end if;

  -- 2. A OS. Número, status e token vêm do trigger preparar_nova_os.
  insert into public.ordens_servico
    (cliente_id, equipamento, descricao_problema, acessorios,
     previsao_entrega, origem, numero_serie, estado_entrada)
  values (
    v_cliente_id,
    trim(p_equipamento),
    trim(p_descricao_problema),
    nullif(trim(p_acessorios), ''),
    p_previsao_entrega,
    p_origem,
    nullif(upper(trim(p_numero_serie)), ''),
    nullif(trim(p_estado_entrada), '')
  )
  returning * into v_os;

  -- 3. Valor estimado vira o primeiro item, marcado como estimativa.
  --    O total é recalculado pelo trigger recalcular_valor_os,
  --    então relemos a OS.
  if p_valor_estimado is not null and p_valor_estimado > 0 then
    insert into public.itens_os
      (os_id, tipo, descricao, quantidade, valor_unitario, estimativa)
    values (v_os.id, 'servico', 'Orçamento inicial', 1, p_valor_estimado, true);

    select * into v_os from public.ordens_servico where id = v_os.id;
  end if;

  return v_os;
end;
$$;

revoke execute on function public.criar_os_digitada(
  text, text, uuid, text, text, text, text, numeric, date, text, text, text
) from public, anon;

grant execute on function public.criar_os_digitada(
  text, text, uuid, text, text, text, text, numeric, date, text, text, text
) to authenticated;

-- detalhe_os devolve os três campos novos.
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
    'numero_serie',        o.numero_serie,
    'estado_entrada',      o.estado_entrada,
    'servico_realizado',   o.servico_realizado,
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
