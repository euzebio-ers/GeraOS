-- Motivo ao pular a aprovação.
--
-- Passar a OS para "Em andamento" sem a aprovação do orçamento registrada
-- continua permitido (garantia, cliente que aprovou no balcão), mas agora
-- exige um motivo, que vai para o histórico. Com a aprovação feita pelo
-- link, nada muda. Os parâmetros da função não mudam.

create or replace function public.alterar_status_os(
  p_os_id       uuid,
  p_novo_status public.status_os,
  p_observacao  text default null
)
returns public.ordens_servico
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_os         public.ordens_servico;
  v_anterior   public.status_os;
  v_observacao text := nullif(trim(p_observacao), '');
begin
  select * into v_os
  from public.ordens_servico
  where id = p_os_id
  for update;

  if not found or not public.eh_membro(v_os.organizacao_id) then
    raise exception 'OS não encontrada' using errcode = 'P0002';
  end if;

  v_anterior := v_os.status;

  if v_anterior = 'entregue' and p_novo_status = 'em_analise' then
    -- Reabertura (retorno em garantia): só administrador, com motivo
    if not public.eh_admin(v_os.organizacao_id) then
      raise exception 'Apenas administradores podem reabrir uma OS entregue'
        using errcode = '42501';
    end if;
    if v_observacao is null then
      raise exception 'Informe o motivo da reabertura';
    end if;
  elsif not public.transicao_status_valida(v_anterior, p_novo_status) then
    raise exception 'Transição de status não permitida: % para %', v_anterior, p_novo_status;
  end if;

  if p_novo_status = 'cancelada' and v_observacao is null then
    raise exception 'Informe o motivo do cancelamento';
  end if;

  -- Começar o serviço sem a aprovação registrada (pelo link) exige dizer
  -- como o cliente aprovou: no balcão, por telefone, garantia sem custo…
  -- Fica no histórico, como prova da autorização (CDC, art. 39, VI).
  if p_novo_status = 'em_andamento' and v_observacao is null
     and not exists (
       select 1 from public.assinaturas_os a
        where a.os_id = v_os.id and a.momento = 'aprovacao' and a.aprovado
     ) then
    raise exception 'Informe como o cliente aprovou o serviço';
  end if;

  update public.ordens_servico
     set status = p_novo_status,
         entregue_em = case
           when p_novo_status = 'entregue'   then now()
           when p_novo_status = 'em_analise' then null
           else entregue_em
         end
   where id = p_os_id
  returning * into v_os;

  insert into public.historico_status_os
    (organizacao_id, os_id, status_anterior, status_novo, alterado_por, observacao)
  values
    (v_os.organizacao_id, v_os.id, v_anterior, p_novo_status, auth.uid(), v_observacao);

  return v_os;
end;
$$;
