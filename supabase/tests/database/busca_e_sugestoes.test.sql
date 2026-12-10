begin;
create extension if not exists pgtap with schema extensions;

select plan(7);

insert into auth.users (id, email) values
  ('22222222-2222-2222-2222-222222222222', 'tecnico.a@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Assistência B');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Técnico A', 'tecnico');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'João Lima',     '+5575999990000'),
  ('c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Outro Cliente', '+5575988880000');

insert into public.ordens_servico (organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'iPhone 12',    'Tela quebrada'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'iPhone 12',    'Bateria viciada'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'Iphone  12',   'Não carrega'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'Câmera Canon', 'Lente travada'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', 'Impressora HP', 'Atolando');

set local role authenticated;
set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

select is(
  (select nome_busca from public.clientes_resumo where nome = 'João Lima'),
  'joao lima',
  'O nome do cliente fica sem acento e em minúsculas para a busca'
);

select is(
  (select count(*)::int from public.clientes_resumo where nome_busca like '%joao%'),
  1,
  'Buscar "joao" acha "João Lima"'
);

select is(
  (select count(*)::int from public.ordens_servico_resumo where busca like '%joao%'),
  4,
  'A busca das OS acha pelo nome do cliente sem acento'
);

select is(
  (select count(*)::int from public.ordens_servico_resumo where busca like '%camera%'),
  1,
  'A busca das OS acha o aparelho sem acento'
);

select results_eq(
  $$ select equipamento, usos from public.sugestoes_equipamentos() $$,
  $$ values ('iPhone 12', 3::bigint), ('Câmera Canon', 1::bigint) $$,
  'Variações viram uma sugestão só, a mais usada primeiro, e só da própria empresa'
);

reset role;

select is(
  has_function_privilege('anon', 'public.sugestoes_equipamentos()', 'execute'),
  false,
  'Quem não está logado não chama as sugestões'
);

select is(
  has_function_privilege('authenticated', 'public.sugestoes_equipamentos()', 'execute'),
  true,
  'Quem está logado chama as sugestões'
);

select * from finish();
rollback;
