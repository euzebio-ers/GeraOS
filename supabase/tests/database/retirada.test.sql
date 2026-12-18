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

-- OS 1 pronta para retirar; OS 2 aguardando aprovação, com item.
insert into public.ordens_servico (id, organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Galaxy A05', 'Não carrega'),
  ('dddddddd-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Notebook Dell', 'Tela azul');

insert into public.itens_os (organizacao_id, os_id, tipo, descricao, quantidade, valor_unitario) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'dddddddd-0000-0000-0000-000000000002',
   'peca', 'Fonte', 1, 150);

update public.ordens_servico set status = 'pronta'
 where id = 'dddddddd-0000-0000-0000-000000000001';
update public.ordens_servico set status = 'aguardando_aprovacao'
 where id = 'dddddddd-0000-0000-0000-000000000002';

set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select ok(
  (select expira_em between now() + interval '14 minutes' and now() + interval '16 minutes'
     from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000001', 'assinar_entrega')),
  'O link da retirada vale 15 minutos'
);

select ok(
  (select expira_em > now() + interval '47 hours'
     from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000002', 'aprovar_orcamento')),
  'O link do orçamento continua valendo 48 horas'
);

reset role;

select is(
  (select count(*)::int from public.links_cliente
    where os_id = 'dddddddd-0000-0000-0000-000000000001'
      and expira_em <= now() + interval '15 minutes'),
  1,
  'O banco guarda a validade curta do link da retirada'
);

select * from finish();
rollback;
