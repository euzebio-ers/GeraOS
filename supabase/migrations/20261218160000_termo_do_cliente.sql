-- Termo de responsabilidade do cliente.
--
-- O cliente assina UMA vez, no balcão, o termo de responsabilidade. A
-- assinatura fica no cadastro dele e vale para as próximas OS. Com o termo
-- assinado, o que ele faz pelo link (aprovar o orçamento, confirmar a entrada
-- ou a retirada) vira um aceite eletrônico: um toque em "Aprovar" ou
-- "Confirmar", sem desenhar de novo. O banco guarda, como antes, o documento
-- que ele viu, o hash, o IP e o navegador.

-- ===== 1. O termo no cadastro do cliente =====
alter table public.clientes
  add column termo_nome        text check (termo_nome is null or char_length(termo_nome) between 2 and 120),
  add column termo_assinatura  text check (termo_assinatura is null or char_length(termo_assinatura) between 10 and 60000),
  add column termo_texto       text check (termo_texto is null or char_length(termo_texto) between 50 and 20000),
  add column termo_hash        text,
  add column termo_versao      integer,
  add column termo_assinado_em timestamptz,
  add column termo_coletado_por uuid references auth.users (id) on delete set null;

-- ===== 2. Resposta pelo link sem desenho, valendo o termo =====
alter table public.assinaturas_os
  add column por_termo boolean not null default false;

alter table public.assinaturas_os drop constraint assinaturas_os_check;
alter table public.assinaturas_os add constraint assinaturas_os_check check (
  (momento <> 'aprovacao' and aprovado is null and (tracos is not null or por_termo))
  or (momento = 'aprovacao' and aprovado is not null
      and (not aprovado or tracos is not null or por_termo))
);

-- ===== 3. O cliente assina o termo no balcão =====
-- O app manda o texto exato que o cliente leu; o banco guarda o texto, a
-- versão e o hash. Assinar de novo substitui o termo anterior.
create function public.assinar_termo(
  p_cliente_id uuid,
  p_nome       text,
  p_tracos     text,
  p_texto      text,
  p_versao     integer
)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cliente public.clientes;
  v_nome    text := trim(coalesce(p_nome, ''));
  v_agora   timestamptz := now();
begin
  select * into v_cliente from public.clientes where id = p_cliente_id for update;

  if not found or not public.eh_membro(v_cliente.organizacao_id)
     or v_cliente.excluido_em is not null then
    raise exception 'Cliente não encontrado' using errcode = 'P0002';
  end if;

  if char_length(v_nome) not between 2 and 120 then
    raise exception 'Informe o nome de quem assina (de 2 a 120 letras)';
  end if;

  if p_tracos is null or char_length(p_tracos) < 10 then
    raise exception 'Peça para o cliente assinar no quadro';
  end if;

  if p_texto is null or char_length(p_texto) < 50 then
    raise exception 'Texto do termo inválido';
  end if;

  update public.clientes
     set termo_nome         = v_nome,
         termo_assinatura   = p_tracos,
         termo_texto        = p_texto,
         termo_hash         = encode(extensions.digest(p_texto, 'sha256'), 'hex'),
         termo_versao       = coalesce(p_versao, 1),
         termo_assinado_em  = v_agora,
         termo_coletado_por = auth.uid()
   where id = v_cliente.id;

  return v_agora;
end;
$$;

revoke execute on function public.assinar_termo(uuid, text, text, text, integer) from public, anon;
grant execute on function public.assinar_termo(uuid, text, text, text, integer) to authenticated;

-- ===== 4. O link diz se o cliente já tem o termo =====
create or replace function public.ver_link_cliente(p_token text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
           'situacao', case
             when l.usado_em is not null     then 'usado'
             when l.cancelado_em is not null then 'cancelado'
             when l.expira_em <= now()       then 'expirado'
             else 'valido'
           end,
           'finalidade', l.finalidade,
           'expira_em',  l.expira_em,
           'empresa',    jsonb_build_object('nome', g.nome, 'telefone', g.telefone),
           'tem_termo',  c.termo_assinado_em is not null,
           'termo_assinado_em', c.termo_assinado_em,
           'documento',  case
             when l.usado_em is null and l.cancelado_em is null and l.expira_em > now()
             then public.documento_para_assinatura(l.os_id)
           end
         )
    from public.links_cliente l
    join public.organizacoes g on g.id = l.organizacao_id
    join public.ordens_servico o on o.id = l.os_id
    join public.clientes c on c.id = o.cliente_id
   where l.token_hash = public.hash_convite(p_token);
$$;

-- ===== 5. Resposta pelo link: sem desenho quando há termo =====
create or replace function public.responder_link_cliente(
  p_token      text,
  p_nome       text,
  p_tracos     text    default null,
  p_aprovado   boolean default null,
  p_observacao text    default null
)
returns public.momento_assinatura
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_link    public.links_cliente;
  v_os      public.ordens_servico;
  v_momento public.momento_assinatura;
  v_nome    text := trim(coalesce(p_nome, ''));
  v_doc     jsonb;
  v_termo   boolean;
  v_por_termo boolean := false;
begin
  select * into v_link
    from public.links_cliente
   where token_hash = public.hash_convite(p_token)
   for update;

  if not found then
    raise exception 'Link inválido' using errcode = 'P0002';
  elsif v_link.usado_em is not null then
    raise exception 'Este link já foi usado';
  elsif v_link.cancelado_em is not null then
    raise exception 'Este link foi substituído por um mais novo';
  elsif v_link.expira_em <= now() then
    raise exception 'Este link venceu. Peça um novo à assistência.';
  end if;

  select * into v_os from public.ordens_servico where id = v_link.os_id for update;

  v_momento := case v_link.finalidade
    when 'aprovar_orcamento' then 'aprovacao'
    when 'assinar_entrada'   then 'entrada'
    else 'entrega'
  end::public.momento_assinatura;

  if v_momento = 'aprovacao' then
    if p_aprovado is null then
      raise exception 'Diga se aprova ou não o orçamento';
    end if;
    if v_os.status not in ('aberta', 'em_analise', 'aguardando_aprovacao') then
      raise exception 'Este orçamento não está mais aguardando aprovação';
    end if;
  end if;

  if char_length(v_nome) not between 2 and 120 then
    raise exception 'Informe seu nome (de 2 a 120 letras)';
  end if;

  -- Sem desenho, vale o termo assinado no balcão (aceite eletrônico).
  if (v_momento <> 'aprovacao' or p_aprovado) and p_tracos is null then
    select c.termo_assinado_em is not null into v_termo
      from public.clientes c
     where c.id = v_os.cliente_id;
    if not coalesce(v_termo, false) then
      raise exception 'Assine no quadro antes de confirmar';
    end if;
    v_por_termo := true;
  end if;

  v_doc := public.documento_para_assinatura(v_os.id);

  insert into public.assinaturas_os
    (organizacao_id, os_id, momento, aprovado, nome, tracos, observacao, origem,
     por_termo, documento, hash_documento, ip, navegador)
  values
    (v_os.organizacao_id, v_os.id, v_momento,
     case when v_momento = 'aprovacao' then p_aprovado end,
     v_nome, p_tracos, nullif(trim(p_observacao), ''), 'link', v_por_termo,
     v_doc, encode(extensions.digest(v_doc::text, 'sha256'), 'hex'),
     public.cabecalho_da_requisicao('x-forwarded-for'),
     public.cabecalho_da_requisicao('user-agent'));

  update public.links_cliente set usado_em = now() where id = v_link.id;

  if v_momento = 'aprovacao' and p_aprovado then
    update public.ordens_servico set status = 'em_andamento' where id = v_os.id;

    insert into public.historico_status_os
      (organizacao_id, os_id, status_anterior, status_novo, alterado_por, observacao)
    values
      (v_os.organizacao_id, v_os.id, v_os.status, 'em_andamento', null,
       'Orçamento aprovado pelo cliente pelo link.');
  end if;

  return v_momento;
end;
$$;

-- ===== 6. O detalhe da OS traz o termo do cliente =====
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
      'termo_nome',        c.termo_nome,
      'termo_assinatura',  c.termo_assinatura,
      'termo_assinado_em', c.termo_assinado_em,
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
    ), '[]'::jsonb),
    'assinaturas', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'momento',        a.momento,
          'aprovado',       a.aprovado,
          'nome',           a.nome,
          'tracos',         a.tracos,
          'observacao',     a.observacao,
          'origem',         a.origem,
          'por_termo',      a.por_termo,
          'hash_documento', a.hash_documento,
          'assinado_em',    a.assinado_em
        ) order by a.assinado_em
      )
      from public.assinaturas_os a
      where a.os_id = o.id
    ), '[]'::jsonb)
  )
  from public.ordens_servico o
  join public.clientes c
    on c.id = o.cliente_id
   and c.organizacao_id = o.organizacao_id
  where o.id = p_os_id;
$$;
