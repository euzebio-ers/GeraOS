begin;
create extension if not exists pgtap with schema extensions;

select plan(14);

-- ===== Preparação (superusuário) =====
insert into auth.users (id, email) values
  ('22222222-2222-2222-2222-222222222222', 'tecnico.a@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Técnico A', 'tecnico');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Maria Souza', '+5575999990000');

-- ===== Técnico A =====
set local role authenticated;
set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

select lives_ok(
  $$ select public.criar_os_digitada(
       p_equipamento        => 'Notebook Dell Inspiron 15',
       p_descricao_problema => 'Tela quebrada',
       p_cliente_id         => 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1'
     ) $$,
  'Cria a OS'
);

select lives_ok(
  $$ insert into public.itens_os (os_id, tipo, descricao, quantidade, valor_unitario)
     select id, 'peca', 'Tela (conjunto)', 1, 320 from public.ordens_servico $$,
  'Adiciona a peça'
);

select lives_ok(
  $$ insert into public.itens_os (os_id, tipo, descricao, quantidade, valor_unitario)
     select id, 'servico', 'Mão de obra', 1, 60 from public.ordens_servico $$,
  'Adiciona a mão de obra'
);

select is(
  (select valor_total from public.ordens_servico), 380::numeric,
  'O total soma a peça e a mão de obra'
);

select lives_ok(
  $$ update public.itens_os set trazida_pelo_cliente = true
      where descricao = 'Tela (conjunto)' $$,
  'Marca a peça como trazida pelo cliente'
);

select is(
  (select valor_total from public.ordens_servico), 60::numeric,
  'A peça trazida pelo cliente não entra no total'
);

select is(
  (select count(*)::int from public.itens_os), 2,
  'A peça continua no orçamento'
);

select lives_ok(
  $$ update public.ordens_servico set desconto_percentual = 10 $$,
  'Dá 10% de desconto'
);

select results_eq(
  $$ select desconto, valor_total from public.ordens_servico $$,
  $$ values (6::numeric, 54::numeric) $$,
  'O desconto em % incide só sobre o que é cobrado'
);

select is(
  (select exists (
     select 1
       from jsonb_array_elements(
              public.detalhe_os((select id from public.ordens_servico))->'itens'
            ) e
      where e->>'descricao' = 'Tela (conjunto)'
        and (e->>'trazida_pelo_cliente')::boolean)),
  true,
  'O detalhe da OS devolve a marca da peça'
);

select lives_ok(
  $$ update public.itens_os set trazida_pelo_cliente = false
      where descricao = 'Tela (conjunto)' $$,
  'Desmarca a peça'
);

select is(
  (select valor_total from public.ordens_servico), 342::numeric,
  'Desmarcada, a peça volta ao total e o desconto de 10% acompanha'
);

select throws_ok(
  $$ update public.itens_os set trazida_pelo_cliente = true
      where descricao = 'Mão de obra' $$,
  '23514', null,
  'Serviço não pode ser marcado como trazido pelo cliente'
);

-- ===== Conferência =====
reset role;

select is(
  has_column_privilege('authenticated', 'public.itens_os', 'trazida_pelo_cliente', 'update'),
  true,
  'O app pode marcar e desmarcar a peça'
);

select * from finish();
rollback;
