-- Nome travado nas assinaturas.
--
-- Quem assina o termo, a resposta pelo link e a confirmação no balcão é
-- sempre o cliente da OS. O banco passa a gravar o nome do cadastro do
-- cliente e ignora o nome que o app enviar. Para corrigir um nome errado,
-- corrige-se o cadastro antes de assinar. Os parâmetros não mudam.

-- ===== 1. Resposta pelo link =====
create or replace function public.responder_link_cliente(
  p_token      text,
  p_nome       text,
  p_tracos     text    default null,
  p_aprovado   boolean default null,
  p_observacao text    default null,
  p_termo_texto  text    default null,
  p_termo_versao integer default null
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

  -- Quem assina é o cliente da OS: o nome vem do cadastro, não do app.
  select left(trim(c.nome), 120) into v_nome
    from public.clientes c
   where c.id = v_os.cliente_id;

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

  -- Aceitou o termo junto: a mesma assinatura vale para o termo, que fica
  -- no cadastro do cliente. Na recusa, o termo é ignorado. Se o cliente já
  -- tem termo, o que vale é o primeiro.
  if p_termo_texto is not null and (v_momento <> 'aprovacao' or p_aprovado) then
    if p_tracos is null or char_length(p_tracos) < 10 then
      raise exception 'Assine no quadro para aceitar o termo';
    end if;
    if char_length(p_termo_texto) not between 50 and 20000 then
      raise exception 'Texto do termo inválido';
    end if;

    update public.clientes
       set termo_nome         = v_nome,
           termo_assinatura   = p_tracos,
           termo_texto        = p_termo_texto,
           termo_hash         = encode(extensions.digest(p_termo_texto, 'sha256'), 'hex'),
           termo_versao       = coalesce(p_termo_versao, 1),
           termo_assinado_em  = now(),
           termo_coletado_por = null
     where id = v_os.cliente_id
       and termo_assinado_em is null;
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

-- ===== 2. Confirmação no balcão =====
create or replace function public.assinar_no_balcao(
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

  -- Quem assina é o cliente da OS: o nome vem do cadastro, não do app.
  select left(trim(c.nome), 120) into v_nome
    from public.clientes c
   where c.id = v_os.cliente_id;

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

-- ===== 3. Termo de responsabilidade no balcão =====
create or replace function public.assinar_termo(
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

  -- O termo é assinado em nome do cliente do cadastro, não do que o app mandar.
  v_nome := left(trim(v_cliente.nome), 120);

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
