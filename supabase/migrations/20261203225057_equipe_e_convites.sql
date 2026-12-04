-- Equipe e convites (RF007): o administrador convida técnicos por um link
-- de uso único (QR code ou WhatsApp), válido por 48 horas.
-- O banco guarda só o hash do código do convite, nunca o código em si.

create table public.convites (
  id             uuid primary key default gen_random_uuid(),
  organizacao_id uuid not null references public.organizacoes (id) on delete cascade,
  papel          public.papel_membro not null default 'tecnico',
  token_hash     text not null unique,
  criado_por     uuid references auth.users (id) on delete set null,
  criado_em      timestamptz not null default now(),
  expira_em      timestamptz not null default now() + interval '48 hours',
  usado_em       timestamptz,
  usado_por      uuid references auth.users (id) on delete set null,
  cancelado_em   timestamptz
);

create index convites_organizacao_idx on public.convites (organizacao_id, criado_em desc);

alter table public.convites enable row level security;

revoke all on public.convites from anon, authenticated;
grant select on public.convites to authenticated;
grant select, insert, update, delete on public.convites to service_role;

create policy "admin ve os convites da organizacao"
  on public.convites for select to authenticated
  using (public.eh_admin(organizacao_id));

-- Hash do código do convite (o mesmo cálculo em todas as funções)
create function public.hash_convite(p_token text)
returns text
language sql
immutable
set search_path = ''
as $$
  select encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex');
$$;

revoke execute on function public.hash_convite(text) from public, anon, authenticated;

-- 1. Admin cria um convite. O código só é devolvido aqui, uma única vez.
create function public.criar_convite()
returns table (id uuid, token text, expira_em timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org     uuid := public.organizacao_do_usuario();
  v_token   text := encode(extensions.gen_random_bytes(24), 'hex');
  v_convite public.convites;
begin
  if v_org is null or not public.eh_admin(v_org) then
    raise exception 'Apenas administradores podem convidar' using errcode = '42501';
  end if;

  if (select count(*) from public.convites c
       where c.organizacao_id = v_org
         and c.usado_em is null and c.cancelado_em is null
         and c.expira_em > now()) >= 10 then
    raise exception 'Limite de 10 convites pendentes. Cancele algum antes de criar outro.';
  end if;

  insert into public.convites (organizacao_id, token_hash, criado_por)
  values (v_org, public.hash_convite(v_token), auth.uid())
  returning * into v_convite;

  return query select v_convite.id, v_token, v_convite.expira_em;
end;
$$;

-- 2. Tela do convite: mostra a empresa antes de entrar ou criar a conta.
--    Devolve null se o convite não existe, já foi usado, foi cancelado ou expirou.
create function public.ver_convite(p_token text)
returns json
language sql
stable
security definer
set search_path = ''
as $$
  select json_build_object(
           'organizacao', o.nome,
           'papel', c.papel,
           'expira_em', c.expira_em
         )
    from public.convites c
    join public.organizacoes o on o.id = c.organizacao_id
   where c.token_hash = public.hash_convite(p_token)
     and c.usado_em is null
     and c.cancelado_em is null
     and c.expira_em > now();
$$;

-- 3. Quem foi convidado entra na empresa.
create function public.aceitar_convite(p_token text, p_nome text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_usuario uuid := auth.uid();
  v_convite public.convites;
  v_nome    text := trim(coalesce(p_nome, ''));
begin
  if v_usuario is null then
    raise exception 'Usuário não autenticado' using errcode = '42501';
  end if;

  select * into v_convite
    from public.convites
   where token_hash = public.hash_convite(p_token)
   for update;

  if not found then
    raise exception 'Convite inválido' using errcode = 'P0002';
  elsif v_convite.usado_em is not null then
    raise exception 'Este convite já foi usado';
  elsif v_convite.cancelado_em is not null then
    raise exception 'Este convite foi cancelado';
  elsif v_convite.expira_em <= now() then
    raise exception 'Este convite expirou. Peça um novo ao administrador.';
  end if;

  if exists (select 1 from public.membros m where m.usuario_id = v_usuario and m.ativo) then
    raise exception 'Usuário já pertence a uma organização';
  end if;

  if char_length(v_nome) not between 2 and 120 then
    raise exception 'Informe seu nome (de 2 a 120 letras)';
  end if;

  insert into public.membros (organizacao_id, usuario_id, nome, papel)
  values (v_convite.organizacao_id, v_usuario, v_nome, v_convite.papel)
  on conflict (organizacao_id, usuario_id)
  do update set ativo = true, papel = excluded.papel, nome = excluded.nome;

  update public.convites
     set usado_em = now(), usado_por = v_usuario
   where id = v_convite.id;

  return v_convite.organizacao_id;
end;
$$;

-- 4. Admin cancela um convite que ainda não foi usado.
create function public.cancelar_convite(p_convite_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_convite public.convites;
begin
  select * into v_convite
    from public.convites
   where id = p_convite_id
   for update;

  if not found or not public.eh_admin(v_convite.organizacao_id) then
    raise exception 'Convite não encontrado' using errcode = 'P0002';
  end if;

  if v_convite.usado_em is not null then
    raise exception 'Este convite já foi usado';
  end if;

  update public.convites
     set cancelado_em = coalesce(cancelado_em, now())
   where id = p_convite_id;
end;
$$;

-- 5. Lista da equipe, com o e-mail de cada membro (que fica em auth.users).
create function public.listar_equipe()
returns table (
  id uuid, nome text, email text, papel public.papel_membro,
  ativo boolean, eu boolean, criado_em timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select m.id, m.nome, u.email::text, m.papel, m.ativo,
         m.usuario_id = (select auth.uid()), m.criado_em
    from public.membros m
    join auth.users u on u.id = m.usuario_id
   where m.organizacao_id = public.organizacao_do_usuario()
   order by m.ativo desc, m.papel, m.nome;
$$;

revoke execute on function public.criar_convite()               from public, anon;
revoke execute on function public.ver_convite(text)             from public;
revoke execute on function public.aceitar_convite(text, text)   from public, anon;
revoke execute on function public.cancelar_convite(uuid)        from public, anon;
revoke execute on function public.listar_equipe()               from public, anon;
grant  execute on function public.criar_convite()               to authenticated;
grant  execute on function public.ver_convite(text)             to anon, authenticated;
grant  execute on function public.aceitar_convite(text, text)   to authenticated;
grant  execute on function public.cancelar_convite(uuid)        to authenticated;
grant  execute on function public.listar_equipe()               to authenticated;

-- 6. A empresa nunca fica sem administrador ativo.
create function public.proteger_ultimo_admin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.papel = 'administrador' and old.ativo
     and (new.papel <> 'administrador' or not new.ativo)
     and not exists (
       select 1 from public.membros m
        where m.organizacao_id = old.organizacao_id
          and m.id <> old.id
          and m.papel = 'administrador'
          and m.ativo
     ) then
    raise exception 'A empresa precisa de pelo menos um administrador ativo';
  end if;
  return new;
end;
$$;

revoke execute on function public.proteger_ultimo_admin() from public, anon, authenticated;

create trigger membros_proteger_ultimo_admin
  before update of papel, ativo on public.membros
  for each row execute function public.proteger_ultimo_admin();
