begin;
create extension if not exists pgtap with schema extensions;

select plan(8);

insert into auth.users (id, email) values
  ('22222222-2222-2222-2222-222222222222', 'tecnico.a@teste.com'),
  ('33333333-3333-3333-3333-333333333333', 'admin.b@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Assistência B');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Técnico A', 'tecnico'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '33333333-3333-3333-3333-333333333333', 'Admin B',   'administrador');

create temp table ids (nome text primary key, id uuid);
grant all on ids to public;

-- ===== Técnico A =====
set local role authenticated;
set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

insert into ids
select 'com_laudo', (public.criar_os_digitada(
  p_equipamento        => 'Galaxy A05',
  p_descricao_problema => 'Não liga',
  p_cliente_nome       => 'Paula Reis',
  p_cliente_telefone   => '+5571984550912',
  p_numero_serie       => '  r9xx905k9kr ',
  p_estado_entrada     => '  Aparelho empenado; risco na traseira  '
)).id;

select results_eq(
  $$ select numero_serie, estado_entrada from public.ordens_servico
      where id = (select id from ids where nome = 'com_laudo') $$,
  $$ values ('R9XX905K9KR', 'Aparelho empenado; risco na traseira') $$,
  'A OS guarda o número de série (em maiúsculas) e o estado na chegada'
);

insert into ids
select 'sem_laudo', (public.criar_os_digitada(
  p_equipamento        => 'Notebook Dell',
  p_descricao_problema => 'Tela azul',
  p_cliente_nome       => 'Carlos Dias',
  p_cliente_telefone   => '+5571991205567'
)).id;

select results_eq(
  $$ select numero_serie, estado_entrada from public.ordens_servico
      where id = (select id from ids where nome = 'sem_laudo') $$,
  $$ values (null::text, null::text) $$,
  'Os campos novos são opcionais'
);

select lives_ok(
  $$ update public.ordens_servico
        set servico_realizado = 'Troca da tela e teste de touch.',
            numero_serie = '356789104567891'
      where id = (select id from ids where nome = 'com_laudo') $$,
  'A equipe edita o número de série e o serviço realizado'
);

select is(
  public.detalhe_os((select id from ids where nome = 'com_laudo')) ->> 'servico_realizado',
  'Troca da tela e teste de touch.',
  'O detalhe da OS traz o serviço realizado'
);

select is(
  public.detalhe_os((select id from ids where nome = 'com_laudo')) ->> 'numero_serie',
  '356789104567891',
  'O detalhe da OS traz o número de série'
);

select throws_ok(
  $$ update public.ordens_servico set numero_serie = 'ab'
      where id = (select id from ids where nome = 'com_laudo') $$,
  '23514', null,
  'Número de série curto demais é recusado'
);

select throws_ok(
  $$ update public.ordens_servico set servico_realizado = repeat('x', 2001)
      where id = (select id from ids where nome = 'com_laudo') $$,
  '23514', null,
  'Serviço realizado longo demais é recusado'
);

-- ===== Admin B: outra empresa =====
set local request.jwt.claims to '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

update public.ordens_servico set numero_serie = 'INVASOR'
 where id = (select id from ids where nome = 'com_laudo');

reset role;
select is(
  (select numero_serie from public.ordens_servico
    where id = (select id from ids where nome = 'com_laudo')),
  '356789104567891',
  'Outra empresa não altera o número de série'
);

select * from finish();
rollback;
