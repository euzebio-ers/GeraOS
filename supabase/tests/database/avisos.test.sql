begin;
create extension if not exists pgtap with schema extensions;

select plan(8);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'tecnico.a@teste.com'),
  ('22222222-2222-2222-2222-222222222222', 'admin.a@teste.com'),
  ('33333333-3333-3333-3333-333333333333', 'admin.b@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Assistência B');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Técnico A', 'tecnico'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Admin A',   'administrador'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '33333333-3333-3333-3333-333333333333', 'Admin B',   'administrador');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Paula Reis', '+5571984550912');

insert into public.ordens_servico (id, organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Galaxy A05', 'Não carrega');

-- O que já estava visto fica no passado, para as respostas abaixo serem novas.
update public.membros set avisos_vistos_em = now() - interval '1 day';

-- Uma recusa pelo link e uma assinatura no balcão.
insert into public.assinaturas_os
  (organizacao_id, os_id, momento, aprovado, nome, observacao, origem, documento, hash_documento)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'dddddddd-0000-0000-0000-000000000001',
   'aprovacao', false, 'Paula Reis', 'Achei caro.', 'link', '{}', 'x');
insert into public.assinaturas_os
  (organizacao_id, os_id, momento, nome, tracos, origem, documento, hash_documento)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'dddddddd-0000-0000-0000-000000000001',
   'entrada', 'Paula Reis', 'M10 20 L30 40 L50 60', 'balcao', '{}', 'x');

set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select is(
  (select count(*)::int from public.listar_avisos()), 1,
  'Só o que veio pelo link vira aviso'
);

select is(
  (select observacao from public.listar_avisos()), 'Achei caro.',
  'O aviso traz o motivo da recusa'
);

select ok(
  (select novo from public.listar_avisos()),
  'A resposta que chegou depois do último "visto" é nova'
);

select lives_ok(
  $$ select public.marcar_avisos_vistos() $$,
  'O técnico marca os avisos como vistos'
);

select ok(
  not (select novo from public.listar_avisos()),
  'Depois de marcar, o aviso deixa de ser novo'
);

set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

select ok(
  (select novo from public.listar_avisos()),
  'Cada pessoa da equipe tem o seu próprio "visto"'
);

set local request.jwt.claims to '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

select is(
  (select count(*)::int from public.listar_avisos()), 0,
  'Outra empresa não vê os avisos'
);

reset role;
set local role anon;
set local request.jwt.claims to '{"role":"anon"}';

select throws_ok(
  $$ select * from public.listar_avisos() $$,
  '42501', null,
  'Sem login, não há avisos'
);

select * from finish();
rollback;
