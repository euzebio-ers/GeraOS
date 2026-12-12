import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/ordens_servico/domain/campo_laudo.dart';
import 'package:geraos/features/ordens_servico/domain/nova_os.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/os_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';

import '../../helpers/app_teste.dart';

OsDetalhe _os({
  String id = 'os-1',
  StatusOs status = StatusOs.emAndamento,
  String? numeroSerie,
  String? estadoEntrada,
  String? servicoRealizado,
}) => OsDetalhe(
  id: id,
  numero: 127,
  status: status,
  equipamento: 'Galaxy A05',
  descricaoProblema: 'Não liga.',
  numeroSerie: numeroSerie,
  estadoEntrada: estadoEntrada,
  servicoRealizado: servicoRealizado,
  criadoEm: DateTime(2026, 12, 11, 9, 30),
  cliente: const ClienteDaOs(id: 'c1', nome: 'Paula Reis'),
);

/// Abre o detalhe da OS pela lista de Ordens.
Future<OrdensServicoRepositoryFalso> _abrirDetalhe(
  WidgetTester tester,
  OsDetalhe os,
) async {
  final repositorio = OrdensServicoRepositoryFalso(
    ordens: [
      OsResumo(
        id: os.id,
        numero: os.numero,
        status: os.status,
        equipamento: os.equipamento,
        clienteNome: os.cliente.nome,
        criadoEm: os.criadoEm,
      ),
    ],
    detalhes: {os.id: os},
  );
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: true),
    ordensServicoRepository: repositorio,
  );
  await tester.tap(find.text('Ordens'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Paula Reis'));
  await tester.pumpAndSettle();
  return repositorio;
}

/// Toca no lápis de um campo e escreve na janela que abre.
Future<void> _editar(WidgetTester tester, String dica, String texto) async {
  await tester.ensureVisible(find.byTooltip(dica));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip(dica));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    ),
    texto,
  );
  await tester.tap(find.text('Salvar'));
  await tester.pumpAndSettle();
}

/// Abre a Nova OS pelo botão "Criar OS" da Início.
Future<OrdensServicoRepositoryFalso> _abrirNovaOs(WidgetTester tester) async {
  final repositorio = OrdensServicoRepositoryFalso(
    detalhes: {'os-teste': _os(id: 'os-teste')},
  );
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: true),
    ordensServicoRepository: repositorio,
  );
  await tester.tap(find.text('Criar OS'));
  await tester.pumpAndSettle();
  return repositorio;
}

Future<void> _preencher(WidgetTester tester, String rotulo, String texto) =>
    tester.enterText(find.widgetWithText(TextFormField, rotulo), texto);

Future<void> _criarOs(
  WidgetTester tester, {
  required String numeroSerie,
}) async {
  await _preencher(tester, 'Nome completo *', 'Paula Reis');
  await _preencher(tester, 'WhatsApp / telefone com DDD', '71984550912');
  await _preencher(tester, 'Aparelho, marca e modelo *', 'Galaxy A05');
  await _preencher(tester, 'Nº de série / IMEI', numeroSerie);
  await _preencher(tester, 'Defeito relatado *', 'Não liga');
  await _preencher(tester, 'Estado na chegada', '  Tampa trincada  ');
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Criar OS'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Criar OS'));
  await tester.pumpAndSettle();
}

void main() {
  test('O texto do laudo é arrumado antes de ir para o banco', () {
    expect(CampoLaudo.numeroSerie.normalizar('  r9xx905k9kr '), 'R9XX905K9KR');
    expect(
      CampoLaudo.estadoEntrada.normalizar(' Risco na tela '),
      'Risco na tela',
    );
    expect(CampoLaudo.servicoRealizado.normalizar('   '), isNull);
  });

  test('O número de série, se vier, tem de 3 a 40 caracteres', () {
    expect(CampoLaudo.numeroSerie.validar(''), isNull);
    expect(CampoLaudo.numeroSerie.validar('ab'), isNotNull);
    expect(CampoLaudo.numeroSerie.validar('356789104567891'), isNull);
    expect(CampoLaudo.numeroSerie.validar('x' * 41), isNotNull);
  });

  test('A Nova OS envia o número de série e o estado só se preenchidos', () {
    const comLaudo = NovaOs(
      equipamento: 'Galaxy A05',
      descricaoProblema: 'Não liga',
      clienteId: 'c1',
      numeroSerie: 'R9XX905K9KR',
      estadoEntrada: 'Tampa trincada',
    );
    const semLaudo = NovaOs(
      equipamento: 'Galaxy A05',
      descricaoProblema: 'Não liga',
      clienteId: 'c1',
    );

    expect(comLaudo.paraParametros()['p_numero_serie'], 'R9XX905K9KR');
    expect(comLaudo.paraParametros()['p_estado_entrada'], 'Tampa trincada');
    expect(semLaudo.paraParametros().containsKey('p_numero_serie'), isFalse);
    expect(semLaudo.paraParametros().containsKey('p_estado_entrada'), isFalse);
  });

  test('O detalhe da OS lê os campos do laudo', () {
    final os = OsDetalhe.deJson({
      'id': 'os-1',
      'numero': 1,
      'status': 'pronta',
      'equipamento': 'Galaxy A05',
      'descricao_problema': 'Não liga.',
      'numero_serie': 'R9XX905K9KR',
      'estado_entrada': 'Tampa trincada',
      'servico_realizado': 'Troca do conector de carga.',
      'criado_em': '2026-12-11T09:30:00Z',
      'cliente': {'id': 'c1', 'nome': 'Paula Reis'},
      'itens': <dynamic>[],
      'historico': <dynamic>[],
    });

    expect(os.numeroSerie, 'R9XX905K9KR');
    expect(os.estadoEntrada, 'Tampa trincada');
    expect(os.servicoRealizado, 'Troca do conector de carga.');
  });

  testWidgets('A Nova OS envia o número de série e o estado na chegada', (
    tester,
  ) async {
    final repositorio = await _abrirNovaOs(tester);

    await _criarOs(tester, numeroSerie: 'r9xx905k9kr');

    final os = repositorio.criada!;
    expect(os.numeroSerie, 'R9XX905K9KR');
    expect(os.estadoEntrada, 'Tampa trincada');
  });

  testWidgets('Número de série curto demais não deixa criar a OS', (
    tester,
  ) async {
    final repositorio = await _abrirNovaOs(tester);

    await _criarOs(tester, numeroSerie: 'ab');

    expect(find.text('Use pelo menos 3 caracteres.'), findsOneWidget);
    expect(repositorio.criada, isNull);
  });

  testWidgets('O detalhe mostra o laudo e o que falta preencher', (
    tester,
  ) async {
    await _abrirDetalhe(tester, _os(numeroSerie: 'R9XX905K9KR'));

    expect(find.text('R9XX905K9KR'), findsOneWidget);
    expect(find.text('Não registrado.'), findsOneWidget);
    expect(find.text('Preencha ao terminar o serviço.'), findsOneWidget);
  });

  testWidgets('Editar o serviço realizado salva o texto', (tester) async {
    final repositorio = await _abrirDetalhe(tester, _os());

    await _editar(
      tester,
      'Editar serviço realizado',
      'Troca do conector de carga.',
    );

    expect(
      repositorio.camposSalvos[CampoLaudo.servicoRealizado],
      'Troca do conector de carga.',
    );
    expect(find.text('Serviço realizado salvo.'), findsOneWidget);
  });

  testWidgets('O número de série editado vai em maiúsculas', (tester) async {
    final repositorio = await _abrirDetalhe(tester, _os());

    await _editar(tester, 'Editar número de série', 'r9xx905k9kr');

    expect(repositorio.camposSalvos[CampoLaudo.numeroSerie], 'R9XX905K9KR');
  });

  testWidgets('Número de série curto demais não fecha a janela', (
    tester,
  ) async {
    final repositorio = await _abrirDetalhe(tester, _os());

    await _editar(tester, 'Editar número de série', 'ab');

    expect(find.text('Use pelo menos 3 caracteres.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(repositorio.camposSalvos, isEmpty);
  });

  testWidgets('OS entregue mostra o laudo, mas sem lápis', (tester) async {
    await _abrirDetalhe(
      tester,
      _os(
        status: StatusOs.entregue,
        servicoRealizado: 'Troca do conector de carga.',
      ),
    );

    expect(find.text('Troca do conector de carga.'), findsOneWidget);
    expect(find.byTooltip('Editar serviço realizado'), findsNothing);
    expect(find.byTooltip('Editar número de série'), findsNothing);
  });
}
