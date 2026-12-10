begin;
create extension if not exists pgtap with schema extensions;

select plan(14);

insert into auth.users (id, email) values
  ('22222222-2222-2222-2222-222222222222', 'tecnico.a@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '22222222-2222-2222-2222-222222222222', 'Técnico A', 'tecnico');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Maria Souza', '+5575999990000');

set local role authenticated;
set local request.jwt.claims to '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

select lives_ok(
  $$ select public.criar_os_digitada(
       p_equipamento        => 'Notebook Dell Inspiron 15',
       p_descricao_problema => 'Não liga',
       p_cliente_id         => 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1',
       p_valor_estimado     => 150
     ) $$,
  'Cria OS com valor estimado'
);

select is(
  (select estimativa_inicial from public.ordens_servico
    where equipamento = 'Notebook Dell Inspiron 15'),
  null::numeric,
  'Enquanto a estimativa existe, nada é gravado'
);

select lives_ok(
  $$ insert into public.itens_os (os_id, tipo, descricao, quantidade, valor_unitario)
     select id, 'peca', 'Tela (conjunto)', 1, 320
       from public.ordens_servico
      where equipamento = 'Notebook Dell Inspiron 15' $$,
  'Adiciona o primeiro item de verdade'
);

select is(
  (select estimativa_inicial from public.ordens_servico
    where equipamento = 'Notebook Dell Inspiron 15'),
  150::numeric,
  'O valor da estimativa fica gravado na OS'
);

select ok(
  (select estimativa_substituida_em is not null from public.ordens_servico
    where equipamento = 'Notebook Dell Inspiron 15'),
  'O momento da troca fica gravado'
);

select lives_ok(
  $$ insert into public.itens_os (os_id, tipo, descricao, quantidade, valor_unitario)
     select id, 'servico', 'Mão de obra', 1, 60
       from public.ordens_servico
      where equipamento = 'Notebook Dell Inspiron 15' $$,
  'Adiciona o segundo item de verdade'
);

select is(
  (select estimativa_inicial from public.ordens_servico
    where equipamento = 'Notebook Dell Inspiron 15'),
  150::numeric,
  'O segundo item não sobrescreve a estimativa gravada'
);

select lives_ok(
  $$ select public.criar_os_digitada(
       p_equipamento        => 'iPhone 12',
       p_descricao_problema => 'Tela quebrada',
       p_cliente_id         => 'c1c1c1c1-c1c1-c1c1-c1c1-c1c1c1c1c1c1'
     ) $$,
  'Cria OS sem valor estimado'
);

select lives_ok(
  $$ insert into public.itens_os (os_id, tipo, descricao, quantidade, valor_unitario)
     select id, 'peca', 'Película', 1, 30
       from public.ordens_servico
      where equipamento = 'iPhone 12' $$,
  'Adiciona item na OS sem estimativa'
);

select is(
  (select estimativa_inicial from public.ordens_servico
    where equipamento = 'iPhone 12'),
  null::numeric,
  'OS que nunca teve estimativa continua sem valor gravado'
);

select is(
  (public.detalhe_os(
     (select id from public.ordens_servico
       where equipamento = 'Notebook Dell Inspiron 15')
   ) ->> 'estimativa_inicial')::numeric,
  150::numeric,
  'O detalhe da OS devolve a estimativa substituída'
);

select throws_ok(
  $$ update public.ordens_servico set estimativa_inicial = 1 $$,
  '42501', null,
  'Ninguém edita a estimativa gravada pela API'
);

reset role;

select is(
  has_function_privilege('authenticated', 'public.remover_estimativa_os()', 'execute'),
  false,
  'A função do trigger continua sem ser chamável pela API'
);

select is(
  (select prosecdef from pg_proc where proname = 'remover_estimativa_os'),
  true,
  'O trigger é security definer, para gravar a estimativa'
);

select * from finish();
rollback;
