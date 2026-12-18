begin;
create extension if not exists pgtap with schema extensions;

select plan(7);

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

insert into public.ordens_servico (id, cliente_id, equipamento, descricao_problema) values
  ('d1d1d1d1-d1d1-d1d1-d1d1-d1d1d1d1d1d1', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'iPhone 12', 'Tela quebrada'),
  ('d2d2d2d2-d2d2-d2d2-d2d2-d2d2d2d2d2d2', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'Notebook Dell', 'Não liga'),
  ('d3d3d3d3-d3d3-d3d3-d3d3-d3d3d3d3d3d3', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'Moto G', 'Bateria'),
  ('d4d4d4d4-d4d4-d4d4-d4d4-d4d4d4d4d4d4', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'Galaxy A54', 'Não carrega');

select lives_ok(
  $$ select public.alterar_status_os('d1d1d1d1-d1d1-d1d1-d1d1-d1d1d1d1d1d1', 'aguardando_aprovacao') $$,
  'aberta → aguardando_aprovacao, sem passar por em_analise'
);

select is(
  (select status::text from public.ordens_servico where id = 'd1d1d1d1-d1d1-d1d1-d1d1-d1d1d1d1d1d1'),
  'aguardando_aprovacao',
  'O novo status ficou gravado'
);

select lives_ok(
  $$ select public.alterar_status_os('d2d2d2d2-d2d2-d2d2-d2d2-d2d2d2d2d2d2', 'em_andamento', 'Aprovado no balcão') $$,
  'aberta → em_andamento, sem passar por em_analise'
);

select is(
  (select count(*)::int from public.historico_status_os
    where os_id = 'd2d2d2d2-d2d2-d2d2-d2d2-d2d2d2d2d2d2'
      and status_anterior = 'aberta' and status_novo = 'em_andamento'),
  1,
  'O pulo fica registrado no histórico'
);

select lives_ok(
  $$ select public.alterar_status_os('d3d3d3d3-d3d3-d3d3-d3d3-d3d3d3d3d3d3', 'em_analise') $$,
  'aberta → em_analise continua permitido'
);

select throws_ok(
  $$ select public.alterar_status_os('d4d4d4d4-d4d4-d4d4-d4d4-d4d4d4d4d4d4', 'pronta') $$,
  'P0001', null,
  'aberta → pronta continua proibido (RN007)'
);

select throws_ok(
  $$ select public.alterar_status_os('d4d4d4d4-d4d4-d4d4-d4d4-d4d4d4d4d4d4', 'entregue') $$,
  'P0001', null,
  'aberta → entregue continua proibido (RN007)'
);

select * from finish();
rollback;
