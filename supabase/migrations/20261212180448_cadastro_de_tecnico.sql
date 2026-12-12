-- Cadastro de técnico pelo administrador (Ajustes › Equipe).
--
-- O administrador informa nome e e-mail; uma Edge Function cria a conta no
-- Supabase Auth, que manda o e-mail de convite, e vincula a pessoa à empresa
-- como técnico. No primeiro acesso, o técnico cria a própria senha.
--
-- Criar conta para outra pessoa exige a chave service_role, que só existe
-- no servidor. Por isso a regra fica dividida em duas funções:
-- 1. organizacao_para_cadastrar_tecnico: roda com o login de quem pede e
--    confere se ele é administrador ativo;
-- 2. vincular_tecnico: só a service_role (a Edge Function) executa.

create function public.organizacao_para_cadastrar_tecnico()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_organizacao uuid := public.organizacao_do_usuario();
begin
  if v_organizacao is null or not public.eh_admin(v_organizacao) then
    raise exception 'Apenas administradores cadastram técnicos'
      using errcode = '42501';
  end if;

  if (select count(*) from public.membros m
       where m.organizacao_id = v_organizacao and m.ativo) >= 20 then
    raise exception 'Limite de 20 pessoas na equipe. Remova alguém antes de cadastrar outra.';
  end if;

  return v_organizacao;
end;
$$;

create function public.vincular_tecnico(
  p_organizacao_id uuid,
  p_usuario_id     uuid,
  p_nome           text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_nome   text := trim(coalesce(p_nome, ''));
  v_membro uuid;
begin
  if char_length(v_nome) not between 2 and 120 then
    raise exception 'Informe o nome do técnico (de 2 a 120 letras)';
  end if;

  if exists (
    select 1 from public.membros m
     where m.usuario_id = p_usuario_id
       and m.ativo
       and m.organizacao_id <> p_organizacao_id
  ) then
    raise exception 'Esta conta já pertence a outra empresa';
  end if;

  insert into public.membros (organizacao_id, usuario_id, nome, papel)
  values (p_organizacao_id, p_usuario_id, v_nome, 'tecnico')
  on conflict (organizacao_id, usuario_id)
  do update set ativo = true, nome = excluded.nome
  returning id into v_membro;

  return v_membro;
end;
$$;

revoke execute on function public.organizacao_para_cadastrar_tecnico() from public, anon;
grant  execute on function public.organizacao_para_cadastrar_tecnico() to authenticated;

revoke execute on function public.vincular_tecnico(uuid, uuid, text) from public, anon, authenticated;
grant  execute on function public.vincular_tecnico(uuid, uuid, text) to service_role;

-- A lista da equipe mostra quem ainda não fez o primeiro acesso.
-- A coluna nova muda o tipo de retorno, então a função é recriada.
drop function public.listar_equipe();

create function public.listar_equipe()
returns table (
  id uuid, nome text, email text, papel public.papel_membro,
  ativo boolean, eu boolean, criado_em timestamptz,
  aguardando_primeiro_acesso boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select m.id, m.nome, u.email::text, m.papel, m.ativo,
         m.usuario_id = (select auth.uid()), m.criado_em,
         u.last_sign_in_at is null
    from public.membros m
    join auth.users u on u.id = m.usuario_id
   where m.organizacao_id = public.organizacao_do_usuario()
   order by m.ativo desc, m.papel, m.nome;
$$;

revoke execute on function public.listar_equipe() from public, anon;
grant  execute on function public.listar_equipe() to authenticated;
