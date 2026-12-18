begin;
create extension if not exists pgtap with schema extensions;

select plan(5);

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'tecnico.a@teste.com');

insert into public.organizacoes (id, nome) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Assistência A');

insert into public.membros (organizacao_id, usuario_id, nome, papel) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Técnico A', 'tecnico');

insert into public.clientes (id, organizacao_id, nome, telefone) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Paula Reis', '+5571984550912');

-- OS 1 em análise, sem aprovação; OS 2 aguardando, aprovada pelo link.
insert into public.ordens_servico (id, organizacao_id, cliente_id, equipamento, descricao_problema) values
  ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Galaxy A05', 'Não carrega'),
  ('dddddddd-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'cccccccc-cccc-cccc-cccc-cccccccccccc', 'Moto G84', 'Tela trincada');

update public.ordens_servico set status = 'em_analise'
 where id = 'dddddddd-0000-0000-0000-000000000001';
update public.ordens_servico set status = 'aguardando_aprovacao'
 where id = 'dddddddd-0000-0000-0000-000000000002';

insert into public.assinaturas_os
  (organizacao_id, os_id, momento, aprovado, nome, tracos, origem, documento, hash_documento)
values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'dddddddd-0000-0000-0000-000000000002',
   'aprovacao', true, 'Paula Reis', 'M10 20 L30 40 L50 60', 'link', '{}'::jsonb, 'x');

set local role authenticated;
set local request.jwt.claims to '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

select throws_ok(
  $$ select public.alterar_status_os('dddddddd-0000-0000-0000-000000000001', 'em_andamento') $$,
  'P0001', 'Informe como o cliente aprovou o serviço',
  'Sem aprovação registrada, pular para em andamento pede o motivo'
);

select lives_ok(
  $$ select public.alterar_status_os('dddddddd-0000-0000-0000-000000000001', 'em_andamento',
       'Aprovou no balcão') $$,
  'Com o motivo, a OS começa'
);

select is(
  (select observacao from public.historico_status_os
    where os_id = 'dddddddd-0000-0000-0000-000000000001' and status_novo = 'em_andamento'),
  'Aprovou no balcão',
  'O motivo fica no histórico'
);

select lives_ok(
  $$ select public.alterar_status_os('dddddddd-0000-0000-0000-000000000002', 'em_andamento') $$,
  'Com a aprovação pelo link, não precisa de motivo'
);

select is(
  (select status::text from public.ordens_servico where id = 'dddddddd-0000-0000-0000-000000000002'),
  'em_andamento',
  'A OS aprovada pelo link entra em andamento'
);

select * from finish();
rollback;
