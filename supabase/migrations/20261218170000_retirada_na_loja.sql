-- A retirada do aparelho é confirmada na loja, com o cliente presente:
-- assinando na tela do balcão ou no próprio celular, por um link que a
-- equipe gera na hora. Por isso o link da retirada vale só 15 minutos.
-- Os demais links continuam valendo 48 horas.

create or replace function public.criar_link_cliente(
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

  -- A retirada é confirmada com o cliente na loja: o link vale pouco tempo.
  if p_finalidade = 'assinar_entrega' then
    update public.links_cliente l
       set expira_em = now() + interval '15 minutes'
     where l.id = v_link.id
    returning * into v_link;
  end if;

  return query select v_token, v_link.expira_em;
end;
$$;
