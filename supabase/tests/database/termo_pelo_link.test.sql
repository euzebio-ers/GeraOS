begin;
create extension if not exists pgtap with schema extensions;

select plan(8);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'tecnico.a@teste.com');

insert into public.organizacoes (id, nome, documento, endereco) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A', '12345678000190', 'Rua A, 10');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Técnico A', 'tecnico');

-- Paula aceita o termo pelo link; Marcos recusa o orçamento.
insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Paula Reis',  '+5571984550912'),
  ('cccccccc-cccc-cccc-cccc-ccccccccccc2', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Marcos Lima', '+5571984550913');

insert into public.ordens_servico (id, organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Galaxy A05', 'Não carrega'),
  ('dddddddd-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-ccccccccccc2', 'Moto G84', 'Tela trincada');

insert into public.itens_os (organizacao_id, os_id, tipo, descricao, quantidade, valor_unitario) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'dddddddd-0000-0000-0000-000000000001', 'peca', 'Conector', 1, 120),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'dddddddd-0000-0000-0000-000000000002', 'peca', 'Tela', 1, 300);

update public.ordens_servico set status = 'aguardando_aprovacao'
 where id in ('dddddddd-0000-0000-0000-000000000001', 'dddddddd-0000-0000-0000-000000000002');

create temp table links (nome text primary key, token text);
grant all on links to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

insert into links select 'paula', token
  from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000001', 'aprovar_orcamento');
insert into links select 'marcos', token
  from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000002', 'aprovar_orcamento');

-- ===== O cliente pelo link, sem login =====
reset role;
set local role anon;
set local request.jwt.claims to '{"role":"anon"}';

select is(
  public.ver_link_cliente((select token from links where nome = 'paula')) #>> '{empresa,documento}',
  '12345678000190',
  'O link traz os dados da empresa para o termo'
);

select is(
  public.ver_link_cliente((select token from links where nome = 'paula')) ->> 'cliente_telefone',
  '+5571984550912',
  'O link traz o telefone do cliente para o termo'
);

select throws_ok(
  $$ select public.responder_link_cliente((select token from links where nome = 'paula'),
       'Paula Reis', null, true, null, repeat('Termo de responsabilidade. ', 5), 1) $$,
  'P0001', null,
  'Sem o desenho, o termo não é aceito'
);

select lives_ok(
  $$ select public.responder_link_cliente((select token from links where nome = 'paula'),
       'Paula Reis', 'M10 20 L30 40 L50 60', true, null,
       repeat('Termo de responsabilidade. ', 5), 1) $$,
  'O cliente aprova e aceita o termo com uma assinatura só'
);

select lives_ok(
  $$ select public.responder_link_cliente((select token from links where nome = 'marcos'),
       'Marcos Lima', null, false, 'Caro', repeat('Termo de responsabilidade. ', 5), 1) $$,
  'Na recusa, o termo é ignorado'
);

reset role;

select ok(
  (select termo_assinatura = 'M10 20 L30 40 L50 60'
      and termo_hash = encode(extensions.digest(repeat('Termo de responsabilidade. ', 5), 'sha256'), 'hex')
      and termo_coletado_por is null
     from public.clientes where id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'),
  'O termo aceito pelo link fica no cadastro do cliente'
);

select ok(
  (select termo_assinado_em is null from public.clientes
    where id = 'cccccccc-cccc-cccc-cccc-ccccccccccc2'),
  'Quem recusou continua sem termo'
);

select is(
  (select count(*)::int from public.assinaturas_os
    where os_id = 'dddddddd-0000-0000-0000-000000000001' and tracos is not null and not por_termo),
  1,
  'A aprovação guarda a mesma assinatura'
);

select * from finish();
rollback;
