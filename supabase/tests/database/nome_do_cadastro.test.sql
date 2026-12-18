begin;
create extension if not exists pgtap with schema extensions;

select plan(3);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'tecnico.a@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Técnico A', 'tecnico');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Paula Reis', '+5571984550912');

insert into public.ordens_servico (id, organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Galaxy A05', 'Não carrega'),
  ('dddddddd-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Moto G84', 'Tela trincada');

update public.ordens_servico set status = 'em_andamento'
 where id = 'dddddddd-0000-0000-0000-000000000001';

create temp table links (nome text primary key, token text);
grant all on links to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select public.assinar_termo('cccccccc-cccc-cccc-cccc-cccccccccccc', 'Outra Pessoa',
  'M10 20 L30 40 L50 60', repeat('Termo de responsabilidade. ', 5), 1);

select public.assinar_no_balcao('dddddddd-0000-0000-0000-000000000001', 'entrada',
  'Outra Pessoa', 'M10 20 L30 40 L50 60');

insert into links select 'entrada', token
  from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000002', 'assinar_entrada');

reset role;
set local role anon;
set local request.jwt.claims to '{"role":"anon"}';

select public.responder_link_cliente((select token from links where nome = 'entrada'),
  'Outra Pessoa', 'M10 20 L30 40 L50 60', null, null);

reset role;

select is(
  (select termo_nome from public.clientes where id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'),
  'Paula Reis',
  'O termo fica no nome do cadastro'
);

select is(
  (select nome from public.assinaturas_os where os_id = 'dddddddd-0000-0000-0000-000000000001'),
  'Paula Reis',
  'A confirmação no balcão fica no nome do cadastro'
);

select is(
  (select nome from public.assinaturas_os where os_id = 'dddddddd-0000-0000-0000-000000000002'),
  'Paula Reis',
  'A resposta pelo link fica no nome do cadastro'
);

select * from finish();
rollback;
