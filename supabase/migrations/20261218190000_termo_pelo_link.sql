-- Termo pelo link.
--
-- O cliente que ainda não tem o termo de responsabilidade pode aceitá-lo no
-- próprio link: ele lê o termo, marca o aceite e assina uma vez no quadro.
-- A mesma assinatura vale para a resposta do link e para o termo, que fica
-- no cadastro dele. O aceite é opcional: sem ele, o link segue pedindo a
-- assinatura a cada etapa.

-- ===== 1. O link traz o que o texto do termo precisa =====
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
           'empresa',    jsonb_build_object(
             'nome', g.nome, 'telefone', g.telefone,
             'documento', g.documento, 'endereco', g.endereco
           ),
           'tem_termo',  c.termo_assinado_em is not null,
           'termo_assinado_em', c.termo_assinado_em,
           -- O telefone entra no texto do termo; só com o link válido.
           'cliente_telefone', case
             when l.usado_em is null and l.cancelado_em is null and l.expira_em > now()
             then c.telefone
           end,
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

-- ===== 2. A resposta pelo link pode levar o termo =====
-- Os parâmetros mudaram: a versão antiga sai e a nova entra.
drop function public.responder_link_cliente(text, text, text, boolean, text);

create function public.responder_link_cliente(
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

revoke execute on function public.responder_link_cliente(text, text, text, boolean, text, text, integer) from public;
grant execute on function public.responder_link_cliente(text, text, text, boolean, text, text, integer) to anon, authenticated;
