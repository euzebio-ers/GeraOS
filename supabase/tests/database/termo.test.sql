begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'tecnico.a@teste.com'),
  ('33333333-3333-3333-3333-333333333333', 'admin.b@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Assistência B');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Técnico A', 'tecnico'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '33333333-3333-3333-3333-333333333333', 'Admin B',   'administrador');

-- Paula vai assinar o termo; Marcos não.
insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Paula Reis',  '+5571984550912'),
  ('cccccccc-cccc-cccc-cccc-ccccccccccc2', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Marcos Lima', '+5571984550913');

insert into public.ordens_servico (id, organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Galaxy A05', 'Não carrega'),
  ('dddddddd-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-ccccccccccc2', 'Moto G84', 'Tela trincada');

insert into public.itens_os (organizacao_id, os_id, tipo, descricao, quantidade, valor_unitario) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'dddddddd-0000-0000-0000-000000000001',
   'peca', 'Conector de carga', 1, 120);

update public.ordens_servico set status = 'aguardando_aprovacao'
 where id = 'dddddddd-0000-0000-0000-000000000001';

create temp table links (nome text primary key, token text);
grant all on links to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select lives_ok(
  $$ select public.assinar_termo('cccccccc-cccc-cccc-cccc-cccccccccccc', 'Paula Reis',
       'M10 20 L30 40 L50 60', repeat('Termo de responsabilidade. ', 5), 1) $$,
  'O cliente assina o termo no balcão'
);

select is(
  (select termo_hash from public.clientes where id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'),
  encode(extensions.digest(repeat('Termo de responsabilidade. ', 5), 'sha256'), 'hex'),
  'O termo guarda o hash do texto que o cliente leu'
);

select throws_ok(
  $$ select public.assinar_termo('cccccccc-cccc-cccc-cccc-ccccccccccc2', 'Marcos Lima',
       null, repeat('Termo de responsabilidade. ', 5), 1) $$,
  'P0001', 'Peça para o cliente assinar no quadro',
  'Sem o desenho, o termo não é assinado'
);

insert into links select 'aprovar', token
  from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000001', 'aprovar_orcamento');
insert into links select 'marcos', token
  from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000002', 'assinar_entrada');

set local request.jwt.claims to '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

select throws_ok(
  $$ select public.assinar_termo('cccccccc-cccc-cccc-cccc-ccccccccccc2', 'Marcos Lima',
       'M10 20 L30 40 L50 60', repeat('Termo de responsabilidade. ', 5), 1) $$,
  'P0002', null,
  'Outra empresa não colhe o termo do cliente'
);

-- ===== O cliente pelo link, sem login =====
reset role;
set local role anon;
set local request.jwt.claims to '{"role":"anon"}';

select ok(
  (public.ver_link_cliente((select token from links where nome = 'aprovar')) ->> 'tem_termo')::boolean,
  'O link avisa que o cliente já tem o termo'
);

select lives_ok(
  $$ select public.responder_link_cliente((select token from links where nome = 'aprovar'),
       'Paula Reis', null, true, null) $$,
  'Com o termo, o cliente aprova sem desenhar'
);

select throws_ok(
  $$ select public.responder_link_cliente((select token from links where nome = 'marcos'),
       'Marcos Lima', null, null, null) $$,
  'P0001', 'Assine no quadro antes de confirmar',
  'Sem o termo, o link ainda pede a assinatura'
);

reset role;

select ok(
  (select por_termo and tracos is null from public.assinaturas_os
    where os_id = 'dddddddd-0000-0000-0000-000000000001' and momento = 'aprovacao'),
  'A aprovação fica registrada como aceite pelo termo'
);

set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select ok(
  public.detalhe_os('dddddddd-0000-0000-0000-000000000001') #>> '{cliente,termo_assinado_em}' is not null,
  'O detalhe da OS traz o termo do cliente'
);

select * from finish();
rollback;
