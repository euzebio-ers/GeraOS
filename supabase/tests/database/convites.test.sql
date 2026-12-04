begin;
create extension if not exists pgtap with schema extensions;

select plan(22);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'admin.a@teste.com'),
  ('22222222-2222-2222-2222-222222222222', 'tecnico@teste.com'),
  ('33333333-3333-3333-3333-333333333333', 'admin.b@teste.com'),
  ('44444444-4444-4444-4444-444444444444', 'outra.pessoa@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Assistência B');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Admin A', 'administrador'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '33333333-3333-3333-3333-333333333333', 'Admin B', 'administrador');

create temp table codigos (nome text primary key, id uuid, token text);
grant all on codigos to public;

-- ===== Admin A cria um convite =====
set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

insert into codigos select 'primeiro', c.id, c.token from public.criar_convite() c;

select is(
  (select char_length(token) from codigos where nome = 'primeiro'), 48,
  'Admin cria um convite e recebe o código'
);

select is(
  (select count(*)::int from public.convites c join codigos k on c.token_hash = k.token), 0,
  'O banco guarda só o hash, nunca o código'
);

select ok(
  (select expira_em between now() + interval '47 hours' and now() + interval '49 hours'
     from public.convites where id = (select id from codigos where nome = 'primeiro')),
  'O convite vale por 48 horas'
);

select throws_ok(
  $$ insert into public.convites (organizacao_id, token_hash)
     values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'x') $$,
  '42501', null,
  'Ninguém cria convite direto na tabela'
);

-- ===== Admin B não enxerga nem cancela convites de A =====
set local request.jwt.claims to '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

select is(
  (select count(*)::int from public.convites), 0,
  'Admin B não vê os convites da Assistência A'
);

select throws_ok(
  $$ select public.cancelar_convite((select id from codigos where nome = 'primeiro')) $$,
  'P0002', 'Convite não encontrado',
  'Admin B não cancela convite da Assistência A'
);

select throws_ok(
  $$ select public.aceitar_convite((select token from codigos where nome = 'primeiro'), 'Admin B') $$,
  'P0001', 'Usuário já pertence a uma organização',
  'Quem já tem empresa não aceita convite de outra'
);

-- ===== Visitante abre o link antes de entrar =====
set local role anon;
set local request.jwt.claims to '{"role":"anon"}';

select is(
  public.ver_convite((select token from codigos where nome = 'primeiro')) ->> 'organizacao',
  'Assistência A',
  'O link do convite mostra o nome da empresa'
);

select ok(
  public.ver_convite('codigo-inventado') is null,
  'Código inventado não mostra nada'
);

select throws_ok(
  $$ select public.aceitar_convite((select token from codigos where nome = 'primeiro'), 'Visitante') $$,
  '42501', null,
  'Visitante sem conta não aceita convite'
);

-- ===== O técnico cria a conta e aceita =====
set local role authenticated;
set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

select throws_ok(
  $$ select public.criar_convite() $$,
  '42501', 'Apenas administradores podem convidar',
  'Quem não tem empresa não cria convite'
);

select is(
  public.aceitar_convite((select token from codigos where nome = 'primeiro'), '  Técnico João  '),
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
  'O técnico aceita o convite e entra na Assistência A'
);

select results_eq(
  $$ select nome, papel::text from public.membros where usuario_id = auth.uid() $$,
  $$ values ('Técnico João', 'tecnico') $$,
  'Ele entra como técnico, com o nome informado'
);

select throws_ok(
  $$ select public.criar_convite() $$,
  '42501', 'Apenas administradores podem convidar',
  'Técnico não cria convite'
);

select results_eq(
  $$ select nome, email, papel::text, eu from public.listar_equipe() $$,
  $$ values ('Admin A', 'admin.a@teste.com', 'administrador', false),
            ('Técnico João', 'tecnico@teste.com', 'tecnico', true) $$,
  'A equipe aparece com nome, e-mail e papel'
);

-- ===== O convite não serve uma segunda vez =====
set local request.jwt.claims to '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';

select throws_ok(
  $$ select public.aceitar_convite((select token from codigos where nome = 'primeiro'), 'Outra Pessoa') $$,
  'P0001', 'Este convite já foi usado',
  'Convite usado não serve para outra pessoa'
);

-- ===== Cancelado e expirado =====
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

insert into codigos select 'cancelado', c.id, c.token from public.criar_convite() c;
insert into codigos select 'expirado',  c.id, c.token from public.criar_convite() c;
do $$ begin perform public.cancelar_convite((select id from codigos where nome = 'cancelado')); end $$;

reset role;
update public.convites set expira_em = now() - interval '1 minute'
 where id = (select id from codigos where nome = 'expirado');
set local role authenticated;

set local request.jwt.claims to '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';

select throws_ok(
  $$ select public.aceitar_convite((select token from codigos where nome = 'cancelado'), 'Outra Pessoa') $$,
  'P0001', 'Este convite foi cancelado',
  'Convite cancelado não funciona'
);

select throws_ok(
  $$ select public.aceitar_convite((select token from codigos where nome = 'expirado'), 'Outra Pessoa') $$,
  'P0001', 'Este convite expirou. Peça um novo ao administrador.',
  'Convite expirado não funciona'
);

-- ===== Desativar e convidar de novo =====
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select throws_ok(
  $$ update public.membros set ativo = false where usuario_id = auth.uid() $$,
  'P0001', 'A empresa precisa de pelo menos um administrador ativo',
  'O único administrador não se desativa'
);

select lives_ok(
  $$ update public.membros set ativo = false
      where usuario_id = '22222222-2222-2222-2222-222222222222' $$,
  'Admin desativa o técnico'
);

insert into codigos select 'volta', c.id, c.token from public.criar_convite() c;

set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

select lives_ok(
  $$ select public.aceitar_convite((select token from codigos where nome = 'volta'), 'Técnico João') $$,
  'Técnico desativado volta com um convite novo'
);

-- ===== Limite de convites pendentes =====
set local request.jwt.claims to '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

do $$ begin perform public.criar_convite() from generate_series(1, 10); end $$;

select throws_ok(
  $$ select public.criar_convite() $$,
  'P0001', 'Limite de 10 convites pendentes. Cancele algum antes de criar outro.',
  'No máximo 10 convites pendentes por empresa'
);

select * from finish();
rollback;
