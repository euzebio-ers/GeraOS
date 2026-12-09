begin;
create extension if not exists pgtap with schema extensions;

select plan(5);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'admin@teste.com'),
  ('22222222-2222-2222-2222-222222222222', 'tecnico@teste.com'),
  ('33333333-3333-3333-3333-333333333333', 'sem.empresa@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Assistência B');

insert into public.membros (organizacao_id, usuario_id, nome, papel, ativo) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Admin', 'administrador', true),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Técnico', 'tecnico', false);

set local role authenticated;

set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
select is(
  public.empresa_que_removeu_acesso(), 'Assistência A',
  'O técnico desativado fica sabendo de qual empresa saiu'
);

set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';
select is(
  public.empresa_que_removeu_acesso(), null,
  'Quem está ativo não tem acesso removido'
);

set local request.jwt.claims to '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';
select is(
  public.empresa_que_removeu_acesso(), null,
  'Quem nunca teve empresa não tem acesso removido'
);

reset role;
insert into public.membros (organizacao_id, usuario_id, nome, papel, ativo) values
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '22222222-2222-2222-2222-222222222222', 'Técnico', 'tecnico', true);
set local role authenticated;

set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';
select is(
  public.empresa_que_removeu_acesso(), null,
  'Quem entrou em outra empresa não vê mais o aviso'
);

set local role anon;
select throws_ok(
  $$ select public.empresa_que_removeu_acesso() $$,
  '42501', null,
  'Visitante sem login não consulta'
);

select * from finish();
rollback;
