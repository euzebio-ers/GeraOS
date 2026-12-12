begin;
create extension if not exists pgtap with schema extensions;

select plan(10);

insert into auth.users (id, email, last_sign_in_at) values
  ('11111111-1111-1111-1111-111111111111', 'admin.a@teste.com', now()),
  ('22222222-2222-2222-2222-222222222222', 'tecnico.a@teste.com', now()),
  ('33333333-3333-3333-3333-333333333333', 'admin.b@teste.com', now()),
  ('44444444-4444-4444-4444-444444444444', 'novo.tecnico@teste.com', null);

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Assistência B');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Admin A',   'administrador'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Técnico A', 'tecnico'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '33333333-3333-3333-3333-333333333333', 'Admin B',   'administrador');

-- ===== Quem pode pedir o cadastro =====
set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select is(
  public.organizacao_para_cadastrar_tecnico(),
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
  'O admin recebe a própria empresa para cadastrar o técnico'
);

set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

select throws_ok(
  $$ select public.organizacao_para_cadastrar_tecnico() $$,
  '42501', null,
  'Técnico não cadastra outros técnicos'
);

set local request.jwt.claims to '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}';

select throws_ok(
  $$ select public.organizacao_para_cadastrar_tecnico() $$,
  '42501', null,
  'Quem não tem empresa não cadastra ninguém'
);

select throws_ok(
  $$ select public.vincular_tecnico(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
       '44444444-4444-4444-4444-444444444444', 'Invasor') $$,
  '42501', null,
  'Pelo app ninguém se vincula sozinho a uma empresa'
);

-- ===== A Edge Function (service_role) vincula o técnico =====
reset role;
set local role service_role;

select lives_ok(
  $$ select public.vincular_tecnico(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
       '44444444-4444-4444-4444-444444444444', '  Carla Mendes  ') $$,
  'A Edge Function vincula o técnico à empresa'
);

reset role;
select is(
  (select nome || ' / ' || papel::text from public.membros
    where usuario_id = '44444444-4444-4444-4444-444444444444'),
  'Carla Mendes / tecnico',
  'O vínculo entra como técnico, com o nome sem espaços sobrando'
);

set local role service_role;

select throws_ok(
  $$ select public.vincular_tecnico(
       'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
       '44444444-4444-4444-4444-444444444444', 'Carla Mendes') $$,
  'P0001', 'Esta conta já pertence a outra empresa',
  'Uma conta não entra em duas empresas'
);

select throws_ok(
  $$ select public.vincular_tecnico(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
       '44444444-4444-4444-4444-444444444444', 'C') $$,
  'P0001', null,
  'Nome curto demais é recusado'
);

-- ===== A lista da equipe mostra quem ainda não entrou =====
reset role;
set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select is(
  (select aguardando_primeiro_acesso from public.listar_equipe()
    where email = 'novo.tecnico@teste.com'),
  true,
  'O técnico novo aparece aguardando o primeiro acesso'
);

select is(
  (select aguardando_primeiro_acesso from public.listar_equipe()
    where email = 'tecnico.a@teste.com'),
  false,
  'Quem já entrou não aparece como aguardando'
);

select * from finish();
rollback;
