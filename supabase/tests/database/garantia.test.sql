begin;
create extension if not exists pgtap with schema extensions;

select plan(5);

insert into auth.users (id, email) values
  ('22222222-2222-2222-2222-222222222222', 'tecnico.a@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Técnico A', 'tecnico');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Maria Souza', '+5575999990000');

set local role authenticated;
set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

insert into public.ordens_servico (id, cliente_id, equipamento, descricao_problema)
values ('d1d1d1d1-d1d1-d1d1-d1d1-d1d1d1d1d1d1', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'iPhone 12', 'Tela quebrada');

select results_eq(
  $$ select tem_garantia from public.ordens_servico $$,
  $$ values (true) $$,
  'A OS nasce com garantia'
);

select lives_ok(
  $$ update public.ordens_servico set tem_garantia = false
     where id = 'd1d1d1d1-d1d1-d1d1-d1d1-d1d1d1d1d1d1' $$,
  'Técnico marca a OS como sem garantia'
);

select results_eq(
  $$ select tem_garantia from public.ordens_servico $$,
  $$ values (false) $$,
  'A garantia fica gravada como não'
);

select is(
  (public.detalhe_os('d1d1d1d1-d1d1-d1d1-d1d1-d1d1d1d1d1d1') ->> 'tem_garantia')::boolean,
  false,
  'O detalhe da OS devolve a garantia'
);

select ok(
  has_column_privilege('authenticated', 'public.ordens_servico', 'tem_garantia', 'update'),
  'O técnico pode alterar a garantia'
);

select * from finish();
rollback;
