begin;
create extension if not exists pgtap with schema extensions;

select plan(18);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'tecnico.a@teste.com'),
  ('33333333-3333-3333-3333-333333333333', 'admin.b@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Assistência B');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Técnico A', 'tecnico'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '33333333-3333-3333-3333-333333333333', 'Admin B',   'administrador');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Paula Reis', '+5571984550912');

-- OS 1 aguardando aprovação, com item; OS 2 em andamento, sem item.
insert into public.ordens_servico (id, organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Galaxy A05', 'Não carrega'),
  ('dddddddd-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Notebook Dell', 'Tela azul');

insert into public.itens_os (organizacao_id, os_id, tipo, descricao, quantidade, valor_unitario) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'dddddddd-0000-0000-0000-000000000001',
   'peca', 'Conector de carga', 1, 120);

update public.ordens_servico set status = 'aguardando_aprovacao'
 where id = 'dddddddd-0000-0000-0000-000000000001';
update public.ordens_servico set status = 'em_andamento'
 where id = 'dddddddd-0000-0000-0000-000000000002';

create temp table links (nome text primary key, token text);
grant all on links to public;

-- ===== A equipe cria os links =====
set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

insert into links select 'antigo', token
  from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000001', 'aprovar_orcamento');
insert into links select 'aprovar', token
  from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000001', 'aprovar_orcamento');

select is(
  (select char_length(token) from links where nome = 'aprovar'), 48,
  'A equipe cria o link e recebe o código'
);

select is(
  (select count(*)::int from public.links_cliente l join links k on l.token_hash = k.token), 0,
  'O banco guarda só o hash do código'
);

select throws_ok(
  $$ select * from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000002', 'assinar_entrega') $$,
  'P0001', 'A entrega só é assinada quando a OS está pronta',
  'Não dá para pedir a assinatura da entrega antes de a OS ficar pronta'
);

set local request.jwt.claims to '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

select throws_ok(
  $$ select * from public.criar_link_cliente('dddddddd-0000-0000-0000-000000000001', 'assinar_entrada') $$,
  'P0002', null,
  'Outra empresa não cria link para a OS'
);

-- ===== O cliente abre o link, sem login =====
reset role;
set local role anon;
set local request.jwt.claims to '{"role":"anon"}';

select is(
  public.ver_link_cliente((select token from links where nome = 'aprovar')) #>> '{documento,itens,0,descricao}',
  'Conector de carga',
  'O cliente vê os itens do orçamento'
);

select is(
  public.ver_link_cliente((select token from links where nome = 'antigo')) ->> 'situacao',
  'cancelado',
  'Um link novo cancela o anterior'
);

select ok(
  public.ver_link_cliente((select token from links where nome = 'antigo')) -> 'documento' = 'null'::jsonb,
  'O link cancelado não mostra a OS'
);

select is(public.ver_link_cliente('codigo-que-nao-existe'), null::jsonb, 'Código inexistente devolve nada');

select throws_ok(
  $$ select count(*) from public.assinaturas_os $$,
  '42501', null,
  'Sem login ninguém lê as assinaturas direto na tabela'
);

-- ===== O cliente aprova =====
select throws_ok(
  format($$ select public.responder_link_cliente(%L, 'Paula Reis', null, true) $$,
         (select token from links where nome = 'aprovar')),
  'P0001', 'Assine no quadro antes de confirmar',
  'Aprovar exige a assinatura'
);

select is(
  public.responder_link_cliente((select token from links where nome = 'aprovar'),
                                '  Paula Reis ', 'M10 10 L20 20 L30 15', true)::text,
  'aprovacao',
  'O cliente aprova o orçamento pelo link'
);

select throws_ok(
  format($$ select public.responder_link_cliente(%L, 'Paula Reis', 'M1 1 L2 2 L3 3', true) $$,
         (select token from links where nome = 'aprovar')),
  'P0001', 'Este link já foi usado',
  'O link vale uma vez só'
);

reset role;

select is(
  (select status::text from public.ordens_servico where id = 'dddddddd-0000-0000-0000-000000000001'),
  'em_andamento',
  'Aprovado, a OS segue para em andamento'
);

select is(
  (select observacao from public.historico_status_os
    where os_id = 'dddddddd-0000-0000-0000-000000000001' and status_novo = 'em_andamento'),
  'Orçamento aprovado pelo cliente pelo link.',
  'O histórico registra a aprovação pelo link'
);

select ok(
  (select hash_documento = encode(extensions.digest(documento::text, 'sha256'), 'hex')
          and nome = 'Paula Reis' and origem = 'link'
     from public.assinaturas_os where momento = 'aprovacao'
      and os_id = 'dddddddd-0000-0000-0000-000000000001'),
  'A assinatura guarda o documento visto e o hash dele'
);

-- ===== No balcão e assinatura da equipe =====
set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select lives_ok(
  $$ select public.assinar_no_balcao('dddddddd-0000-0000-0000-000000000002', 'entrada',
                                     'Paula Reis', 'M5 5 L15 15 L25 5') $$,
  'O cliente assina a entrada no balcão'
);

select lives_ok(
  $$ select public.salvar_minha_assinatura('M0 0 L10 10 L20 0') $$,
  'O técnico cadastra a própria assinatura'
);

select is(
  jsonb_array_length(public.detalhe_os('dddddddd-0000-0000-0000-000000000001') -> 'assinaturas'),
  1,
  'O detalhe da OS traz as assinaturas'
);

select * from finish();
rollback;
