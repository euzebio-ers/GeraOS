begin;
create extension if not exists pgtap with schema extensions;

select plan(6);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'tecnico.a@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Técnico A', 'tecnico');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Paula Reis', '+5571984550912');

-- OS 1 e 2 prontas; OS 3 já marcada como concluída.
insert into public.ordens_servico (id, organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Galaxy A05', 'Não carrega'),
  ('dddddddd-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Moto G84', 'Tela trincada'),
  ('dddddddd-0000-0000-0000-000000000003', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'iPhone 11', 'Bateria');

update public.ordens_servico set status = 'pronta'
 where id in ('dddddddd-0000-0000-0000-000000000001', 'dddddddd-0000-0000-0000-000000000002');
update public.ordens_servico set status = 'entregue', entregue_em = now()
 where id = 'dddddddd-0000-0000-0000-000000000003';

create temp table links (nome text primary key, token text);
grant all on links to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select lives_ok(
  $$ select public.assinar_no_balcao('dddddddd-0000-0000-0000-000000000001', 'entrega',
       'Paula Reis', 'M10 20 L30 40 L50 60') $$,
  'O cliente confirma a retirada no balcão'
);

select public.assinar_no_balcao('dddddddd-0000-0000-0000-000000000003', 'entrega',
  'Paula Reis', 'M10 20 L30 40 L50 60');

insert into links select 'retirada', token
  from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000002', 'assinar_entrega');

reset role;
set local role anon;
set local request.jwt.claims to '{"role":"anon"}';

select public.responder_link_cliente((select token from links where nome = 'retirada'),
  'Paula Reis', 'M10 20 L30 40 L50 60', null, null);

reset role;

select ok(
  (select status = 'entregue' and entregue_em is not null from public.ordens_servico
    where id = 'dddddddd-0000-0000-0000-000000000001'),
  'A retirada no balcão conclui a OS'
);

select is(
  (select alterado_por from public.historico_status_os
    where os_id = 'dddddddd-0000-0000-0000-000000000001' and status_novo = 'entregue'),
  '11111111-1111-1111-1111-111111111111'::uuid,
  'O histórico registra quem colheu a confirmação no balcão'
);

select is(
  (select status::text from public.ordens_servico where id = 'dddddddd-0000-0000-0000-000000000002'),
  'entregue',
  'A retirada pelo celular também conclui a OS'
);

select is(
  (select observacao from public.historico_status_os
    where os_id = 'dddddddd-0000-0000-0000-000000000002' and status_novo = 'entregue'),
  'Retirada confirmada pelo cliente no celular.',
  'O histórico diz que a confirmação veio do celular'
);

select is(
  (select count(*)::int from public.historico_status_os
    where os_id = 'dddddddd-0000-0000-0000-000000000003' and status_anterior = 'pronta'),
  0,
  'OS já concluída não muda nem ganha outro registro'
);

select * from finish();
rollback;
