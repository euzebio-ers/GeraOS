-- Assinatura do cliente e aprovação do orçamento (Etapa 16).
--
-- O cliente responde de dois jeitos:
-- 1. no balcão: assina com o dedo na tela do técnico;
-- 2. por um link de uso único (WhatsApp), sem login: aprova ou recusa o
--    orçamento, ou assina a entrada ou a entrega.
-- Cada resposta guarda o documento exato que o cliente viu (documento) e o
-- hash dele: se a OS mudar depois, dá para provar o que foi assinado.
-- A assinatura fica como os traços do desenho (texto), sem precisar de Storage.

create type public.finalidade_link as enum
  ('aprovar_orcamento', 'assinar_entrada', 'assinar_entrega');

create type public.momento_assinatura as enum ('entrada', 'entrega', 'aprovacao');

-- ===== Tabelas =====
create table public.links_cliente (
  id             uuid primary key default gen_random_uuid(),
  organizacao_id uuid not null references public.organizacoes (id) on delete cascade,
  os_id          uuid not null references public.ordens_servico (id) on delete cascade,
  finalidade     public.finalidade_link not null,
  token_hash     text not null unique,
  criado_por     uuid references auth.users (id) on delete set null,
  criado_em      timestamptz not null default now(),
  expira_em      timestamptz not null default now() + interval '48 hours',
  usado_em       timestamptz,
  cancelado_em   timestamptz
);

create index links_cliente_os_idx on public.links_cliente (os_id, criado_em desc);

create table public.assinaturas_os (
  id             uuid primary key default gen_random_uuid(),
  organizacao_id uuid not null references public.organizacoes (id) on delete cascade,
  os_id          uuid not null references public.ordens_servico (id) on delete cascade,
  momento        public.momento_assinatura not null,
  aprovado       boolean,
  nome           text not null check (char_length(nome) between 2 and 120),
  tracos         text check (tracos is null or char_length(tracos) between 10 and 60000),
  observacao     text check (observacao is null or char_length(observacao) <= 500),
  origem         text not null check (origem in ('balcao', 'link')),
  documento      jsonb not null,
  hash_documento text not null,
  coletada_por   uuid references auth.users (id) on delete set null,
  ip             text check (ip is null or char_length(ip) <= 300),
  navegador      text check (navegador is null or char_length(navegador) <= 300),
  assinado_em    timestamptz not null default now(),
  -- Entrada e entrega sempre têm o desenho; a aprovação diz se aprovou e,
  -- se aprovou, também tem o desenho. A recusa não precisa assinar.
  check (
    (momento <> 'aprovacao' and aprovado is null and tracos is not null)
    or (momento = 'aprovacao' and aprovado is not null
        and (not aprovado or tracos is not null))
  )
);

create index assinaturas_os_os_idx on public.assinaturas_os (os_id, assinado_em);
create index assinaturas_os_org_idx on public.assinaturas_os (organizacao_id, assinado_em desc);

-- Assinatura cadastrada de cada pessoa da equipe (entra pronta no PDF).
alter table public.membros
  add column assinatura text
    check (assinatura is null or char_length(assinatura) between 10 and 60000);

alter table public.links_cliente  enable row level security;
alter table public.assinaturas_os enable row level security;

revoke all on public.links_cliente, public.assinaturas_os from anon, authenticated;
grant select on public.links_cliente, public.assinaturas_os to authenticated;

create policy "membros veem os links da organizacao"
  on public.links_cliente for select to authenticated
  using (public.eh_membro(organizacao_id));

create policy "membros veem as assinaturas da organizacao"
  on public.assinaturas_os for select to authenticated
  using (public.eh_membro(organizacao_id));

-- ===== Funções internas =====
-- O que o cliente vê e assina: a OS como está agora.
create function public.documento_para_assinatura(p_os_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'numero',             o.numero,
    'empresa',            g.nome,
    'cliente',            c.nome,
    'equipamento',        o.equipamento,
    'numero_serie',       o.numero_serie,
    'descricao_problema', o.descricao_problema,
    'estado_entrada',     o.estado_entrada,
    'acessorios',         o.acessorios,
    'diagnostico',        o.diagnostico,
    'servico_realizado',  o.servico_realizado,
    'tem_garantia',       o.tem_garantia,
    'desconto',           o.desconto,
    'valor_total',        o.valor_total,
    'itens', coalesce((
      select jsonb_agg(jsonb_build_object(
               'descricao',            i.descricao,
               'tipo',                 i.tipo,
               'quantidade',           i.quantidade,
               'valor_unitario',       i.valor_unitario,
               'trazida_pelo_cliente', i.trazida_pelo_cliente
             ) order by i.criado_em, i.id)
        from public.itens_os i
       where i.os_id = o.id
    ), '[]'::jsonb)
  )
  from public.ordens_servico o
  join public.clientes c on c.id = o.cliente_id
  join public.organizacoes g on g.id = o.organizacao_id
  where o.id = p_os_id;
$$;

-- Um cabeçalho da requisição (IP, navegador), quando vem pelo app.
create function public.cabecalho_da_requisicao(p_nome text)
returns text
language sql
stable
set search_path = ''
as $$
  select left(nullif(current_setting('request.headers', true), '')::json ->> p_nome, 300);
$$;

revoke execute on function public.documento_para_assinatura(uuid) from public, anon, authenticated;
revoke execute on function public.cabecalho_da_requisicao(text)   from public, anon, authenticated;

-- ===== 1. A equipe cria o link para o cliente =====
-- O código só é devolvido aqui, uma única vez; o banco guarda o hash.
-- Um link novo cancela o anterior da mesma OS e finalidade.
create function public.criar_link_cliente(
  p_os_id      uuid,
  p_finalidade public.finalidade_link
)
returns table (token text, expira_em timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_os    public.ordens_servico;
  v_token text := encode(extensions.gen_random_bytes(24), 'hex');
  v_link  public.links_cliente;
begin
  select * into v_os from public.ordens_servico where id = p_os_id for update;

  if not found or not public.eh_membro(v_os.organizacao_id) then
    raise exception 'OS não encontrada' using errcode = 'P0002';
  end if;

  if p_finalidade = 'aprovar_orcamento' then
    if v_os.status not in ('aberta', 'em_analise', 'aguardando_aprovacao') then
      raise exception 'O orçamento só é enviado antes de o serviço começar';
    end if;
    if not exists (select 1 from public.itens_os i where i.os_id = v_os.id) then
      raise exception 'Adicione pelo menos um item ao orçamento antes de enviar';
    end if;
  elsif p_finalidade = 'assinar_entrada' and v_os.status in ('entregue', 'cancelada') then
    raise exception 'Esta OS já foi encerrada';
  elsif p_finalidade = 'assinar_entrega' and v_os.status not in ('pronta', 'entregue') then
    raise exception 'A entrega só é assinada quando a OS está pronta';
  end if;

  update public.links_cliente l
     set cancelado_em = now()
   where l.os_id = v_os.id
     and l.finalidade = p_finalidade
     and l.usado_em is null
     and l.cancelado_em is null;

  insert into public.links_cliente (organizacao_id, os_id, finalidade, token_hash, criado_por)
  values (v_os.organizacao_id, v_os.id, p_finalidade, public.hash_convite(v_token), auth.uid())
  returning * into v_link;

  return query select v_token, v_link.expira_em;
end;
$$;

-- ===== 2. O cliente abre o link (sem login) =====
-- Devolve null se o código não existe. Para link usado, cancelado ou
-- vencido, diz a situação, mas não mostra a OS.
create function public.ver_link_cliente(p_token text)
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
           'documento',  case
             when l.usado_em is null and l.cancelado_em is null and l.expira_em > now()
             then public.documento_para_assinatura(l.os_id)
           end
         )
    from public.links_cliente l
    join public.organizacoes g on g.id = l.organizacao_id
   where l.token_hash = public.hash_convite(p_token);
$$;

-- ===== 3. O cliente responde pelo link =====
-- Aprovar ou recusar o orçamento, ou assinar a entrada ou a entrega.
-- Aprovado, a OS segue para "em andamento" sozinha.
create function public.responder_link_cliente(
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

  if (v_momento <> 'aprovacao' or p_aprovado) and p_tracos is null then
    raise exception 'Assine no quadro antes de confirmar';
  end if;

  v_doc := public.documento_para_assinatura(v_os.id);

  insert into public.assinaturas_os
    (organizacao_id, os_id, momento, aprovado, nome, tracos, observacao, origem,
     documento, hash_documento, ip, navegador)
  values
    (v_os.organizacao_id, v_os.id, v_momento,
     case when v_momento = 'aprovacao' then p_aprovado end,
     v_nome, p_tracos, nullif(trim(p_observacao), ''), 'link',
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

-- ===== 4. Assinatura no balcão (na tela do técnico) =====
create function public.assinar_no_balcao(
  p_os_id   uuid,
  p_momento public.momento_assinatura,
  p_nome    text,
  p_tracos  text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_os   public.ordens_servico;
  v_nome text := trim(coalesce(p_nome, ''));
  v_doc  jsonb;
  v_id   uuid;
begin
  select * into v_os from public.ordens_servico where id = p_os_id;

  if not found or not public.eh_membro(v_os.organizacao_id) then
    raise exception 'OS não encontrada' using errcode = 'P0002';
  end if;

  if p_momento not in ('entrada', 'entrega') then
    raise exception 'No balcão, o cliente assina a entrada ou a entrega';
  elsif p_momento = 'entrada' and v_os.status in ('entregue', 'cancelada') then
    raise exception 'Esta OS já foi encerrada';
  elsif p_momento = 'entrega' and v_os.status not in ('pronta', 'entregue') then
    raise exception 'A entrega só é assinada quando a OS está pronta';
  end if;

  if char_length(v_nome) not between 2 and 120 then
    raise exception 'Informe o nome de quem assina (de 2 a 120 letras)';
  end if;

  v_doc := public.documento_para_assinatura(v_os.id);

  insert into public.assinaturas_os
    (organizacao_id, os_id, momento, nome, tracos, origem,
     documento, hash_documento, coletada_por)
  values
    (v_os.organizacao_id, v_os.id, p_momento, v_nome, p_tracos, 'balcao',
     v_doc, encode(extensions.digest(v_doc::text, 'sha256'), 'hex'), auth.uid())
  returning id into v_id;

  return v_id;
end;
$$;

-- ===== 5. Cada pessoa da equipe cadastra a própria assinatura =====
-- null apaga a assinatura.
create function public.salvar_minha_assinatura(p_tracos text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.membros
     set assinatura = p_tracos
   where usuario_id = auth.uid()
     and organizacao_id = public.organizacao_do_usuario();

  if not found then
    raise exception 'Usuário sem empresa' using errcode = '42501';
  end if;
end;
$$;

revoke execute on function public.criar_link_cliente(uuid, public.finalidade_link) from public, anon;
revoke execute on function public.ver_link_cliente(text) from public;
revoke execute on function public.responder_link_cliente(text, text, text, boolean, text) from public;
revoke execute on function public.assinar_no_balcao(uuid, public.momento_assinatura, text, text) from public, anon;
revoke execute on function public.salvar_minha_assinatura(text) from public, anon;

grant execute on function public.criar_link_cliente(uuid, public.finalidade_link) to authenticated;
grant execute on function public.ver_link_cliente(text) to anon, authenticated;
grant execute on function public.responder_link_cliente(text, text, text, boolean, text) to anon, authenticated;
grant execute on function public.assinar_no_balcao(uuid, public.momento_assinatura, text, text) to authenticated;
grant execute on function public.salvar_minha_assinatura(text) to authenticated;

-- ===== 6. O detalhe da OS traz as assinaturas e respostas do cliente =====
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
