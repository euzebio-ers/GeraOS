-- Dados de demonstração para a NUVEM (apresentação do TCC).
-- Rode no SQL Editor do Supabase DEPOIS de criar a conta e a empresa pelo site.
-- Troque o e-mail na linha marcada abaixo. Pode rodar só uma vez por empresa.

do $$
declare
  v_email   text := 'geraos.app+demo@gmail.com';  -- <== e-mail da conta de demonstração
  v_usuario uuid;
  v_org     uuid;
  v_os      record;
  v_status  public.status_os;
  v_quando  timestamptz;
  v_passo   interval;
begin
  select u.id, m.organizacao_id
    into v_usuario, v_org
    from auth.users u
    join public.membros m on m.usuario_id = u.id and m.papel = 'administrador'
   where lower(u.email) = lower(v_email);

  if v_org is null then
    raise exception 'Conta % sem empresa. Crie a conta e a empresa pelo site antes.', v_email;
  end if;

  if exists (select 1 from public.clientes where organizacao_id = v_org) then
    raise exception 'A empresa já tem clientes. Os dados de demonstração não foram criados de novo.';
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub', v_usuario)::text, true);

  update public.organizacoes
     set telefone = '+557132341180',
         endereco = 'Av. Sete de Setembro, 1200, Loja 3, Centro, Salvador - BA',
         termos_garantia = 'Garantia de 90 dias para o serviço realizado e para as peças trocadas, '
                        || 'contados da data de entrega. A garantia não cobre quedas, contato com '
                        || 'líquidos ou violação do aparelho por terceiros.'
   where id = v_org;

  insert into public.clientes (organizacao_id, nome, telefone, email) values
    (v_org, 'Vanessa Teixeira',  '+5571998761203', null),
    (v_org, 'Roberto Alves',     '+5571982307781', null),
    (v_org, 'Paulo Sérgio Dias', '+5575991023344', 'paulo.dias@exemplo.com'),
    (v_org, 'Ana Beatriz Lima',  '+5571987012234', null),
    (v_org, 'Carlos Menezes',    '+5571991205567', null),
    (v_org, 'Fernanda Rocha',    '+5571984550912', null),
    (v_org, 'Marina Costa',      '+5571992341180', 'marina.costa@exemplo.com'),
    (v_org, 'João Pereira',      '+5571988124410', null),
    (v_org, 'Lúcia Fernandes',   '+5571996632018', null),
    (v_org, 'Diego Santana',     '+5571981147725', null);

  create temp table demo_os (
    ordem int, cliente text, equipamento text, problema text, acessorios text,
    idade interval, caminho public.status_os[], diagnostico text
  ) on commit drop;

  insert into demo_os values
    (1,  'Vanessa Teixeira',  'Micro-ondas Electrolux', 'Não esquenta', null, '12 days',
         '{cancelada}', null),
    (2,  'Lúcia Fernandes',   'Moto G84', 'Bateria descarregando rápido', 'Carregador', '9 days',
         '{em_analise,em_andamento,pronta,entregue}', 'Bateria com desgaste de 38%. Troca necessária.'),
    (3,  'Ana Beatriz Lima',  'Impressora HP 2774', 'Atolando papel', null, '8 days',
         '{em_analise,em_andamento,pronta,entregue}', 'Roletes de tração sujos e desgastados.'),
    (4,  'Roberto Alves',     'Galaxy A54', 'Não carrega', 'Carregador', '7 days',
         '{em_analise,aguardando_aprovacao,em_andamento,pronta}', 'Conector de carga oxidado.'),
    (5,  'Paulo Sérgio Dias', 'Notebook Lenovo IdeaPad', 'Muito lento para ligar', 'Carregador', '6 days',
         '{em_analise,aguardando_aprovacao}', 'HD com setores defeituosos. Recomendada troca por SSD.'),
    (6,  'Carlos Menezes',    'Smart TV LG 50"', 'Liga, mas fica sem imagem', 'Controle remoto', '4 days',
         '{em_analise,aguardando_aprovacao,em_andamento}', 'Placa T-CON com defeito.'),
    (7,  'Fernanda Rocha',    'Tablet Samsung Tab A', 'Tela não responde ao toque', 'Capinha', '2 days',
         '{em_analise}', null),
    (8,  'Diego Santana',     'PlayStation 5', 'Superaquecendo e desligando sozinho', null, '1 day',
         '{em_analise,em_andamento}', 'Pasta térmica ressecada e cooler com poeira.'),
    (9,  'Marina Costa',      'iPhone 12 · 128 GB · preto', 'Tela trincada após queda. Touch falhando no canto inferior.', 'Capinha', '5 hours',
         '{}', null),
    (10, 'João Pereira',      'Notebook Dell Inspiron 15', 'Não liga', 'Carregador', '40 minutes',
         '{}', null);

  insert into public.ordens_servico
    (organizacao_id, cliente_id, equipamento, descricao_problema, acessorios, diagnostico, criado_em)
  select v_org, c.id, d.equipamento, d.problema, d.acessorios, d.diagnostico, now() - d.idade
    from demo_os d
    join public.clientes c on c.organizacao_id = v_org and c.nome = d.cliente
   order by d.ordem;

  insert into public.itens_os (organizacao_id, os_id, tipo, descricao, quantidade, valor_unitario)
  select v_org, o.id, i.tipo::public.tipo_item_os, i.descricao, i.quantidade, i.valor
    from (values
      ('Moto G84',                   'peca',    'Bateria original',               1, 160),
      ('Moto G84',                   'servico', 'Mão de obra',                    1,  50),
      ('Impressora HP 2774',         'peca',    'Kit de roletes',                 1,  85),
      ('Impressora HP 2774',         'servico', 'Limpeza e ajuste do tracionador', 1, 90),
      ('Galaxy A54',                 'peca',    'Conector de carga',              1, 180),
      ('Galaxy A54',                 'servico', 'Mão de obra',                    1,  40),
      ('Notebook Lenovo IdeaPad',    'peca',    'SSD 480 GB',                     1, 200),
      ('Notebook Lenovo IdeaPad',    'servico', 'Instalação e backup',            1,  50),
      ('Smart TV LG 50"',            'peca',    'Placa T-CON',                    1, 380),
      ('Smart TV LG 50"',            'servico', 'Mão de obra',                    1,  70),
      ('PlayStation 5',              'servico', 'Limpeza interna completa',       1, 120),
      ('PlayStation 5',              'peca',    'Pasta térmica',                  1,  35)
    ) as i(equipamento, tipo, descricao, quantidade, valor)
    join public.ordens_servico o on o.organizacao_id = v_org and o.equipamento = i.equipamento;

  update public.ordens_servico
     set desconto_percentual = 10
   where organizacao_id = v_org and equipamento = 'Smart TV LG 50"';

  for v_os in
    select o.id, o.criado_em, d.caminho
      from demo_os d
      join public.ordens_servico o on o.organizacao_id = v_org and o.equipamento = d.equipamento
  loop
    update public.historico_status_os
       set alterado_em = v_os.criado_em
     where os_id = v_os.id;

    continue when cardinality(v_os.caminho) = 0;

    v_passo  := (now() - v_os.criado_em) * 0.8 / cardinality(v_os.caminho);
    v_quando := v_os.criado_em;
    v_status := 'aberta';

    for i in 1 .. cardinality(v_os.caminho) loop
      v_quando := v_quando + v_passo;
      insert into public.historico_status_os
        (organizacao_id, os_id, status_anterior, status_novo, alterado_por, observacao, alterado_em)
      values
        (v_org, v_os.id, v_status, v_os.caminho[i], v_usuario,
         case when v_os.caminho[i] = 'cancelada' then 'Cliente desistiu do conserto.' end,
         v_quando);
      v_status := v_os.caminho[i];
    end loop;

    update public.ordens_servico
       set status = v_status,
           entregue_em = case when v_status = 'entregue' then v_quando end
     where id = v_os.id;
  end loop;

  raise notice 'Dados de demonstração criados.';
end;
$$;
