-- Retirada confirmada conclui a OS.
--
-- Quando o cliente confirma a retirada (no balcão ou pelo celular, na loja),
-- a OS que estava "Pronta" passa sozinha para "Concluída" (entregue), com a
-- data da entrega e o registro no histórico. Se alguém já tinha marcado a OS
-- como concluída, nada muda.

create function public.concluir_os_na_retirada()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_os public.ordens_servico;
begin
  if new.momento <> 'entrega' then
    return new;
  end if;

  select * into v_os
    from public.ordens_servico
   where id = new.os_id
   for update;

  if v_os.status <> 'pronta' then
    return new;
  end if;

  update public.ordens_servico
     set status = 'entregue',
         entregue_em = now()
   where id = v_os.id;

  insert into public.historico_status_os
    (organizacao_id, os_id, status_anterior, status_novo, alterado_por, observacao)
  values
    (v_os.organizacao_id, v_os.id, 'pronta', 'entregue',
     case when new.origem = 'balcao' then auth.uid() end,
     case when new.origem = 'balcao'
          then 'Retirada confirmada pelo cliente no balcão.'
          else 'Retirada confirmada pelo cliente no celular.'
     end);

  return new;
end;
$$;

revoke execute on function public.concluir_os_na_retirada() from public, anon, authenticated;

create trigger assinaturas_os_concluir_na_retirada
  after insert on public.assinaturas_os
  for each row execute function public.concluir_os_na_retirada();
