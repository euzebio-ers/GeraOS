import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/formatting/moeda.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/os_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';

import '../../helpers/app_teste.dart';

OsDetalhe _os({double? estimativaInicial, DateTime? substituidaEm}) =>
    OsDetalhe(
      id: 'os-1',
      numero: 127,
      status: StatusOs.emAndamento,
      equipamento: 'iPhone 12',
      descricaoProblema: 'Tela trincada.',
      criadoEm: DateTime(2026, 11, 4, 11, 5),
      estimativaInicial: estimativaInicial,
      estimativaSubstituidaEm: substituidaEm,
      cliente: const ClienteDaOs(
        id: 'c1',
        nome: 'Marina Costa',
        telefone: '+5571992341180',
      ),
      historico: [
        RegistroHistorico(
          statusAnterior: StatusOs.aberta,
          statusNovo: StatusOs.emAndamento,
          alteradoEm: DateTime(2026, 11, 6, 9),
        ),
        RegistroHistorico(
          statusNovo: StatusOs.aberta,
          alteradoEm: DateTime(2026, 11, 4, 11, 5),
        ),
      ],
    );

Future<void> _abrirDetalhe(WidgetTester tester, OsDetalhe os) async {
  // Tela alta: o histórico fica no fim e assim já é construído.
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 4000);
  addTearDown(tester.view.reset);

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
  await tester.tap(find.text('Marina Costa'));
  await tester.pumpAndSettle();
}

void main() {
  test('A estimativa substituída vem do banco, ou fica vazia', () {
    final base = {
      'id': 'os-1',
      'numero': 1,
      'status': 'aberta',
      'equipamento': 'iPhone 12',
      'descricao_problema': 'Tela trincada.',
      'criado_em': '2026-11-04T11:05:00Z',
      'cliente': {'id': 'c1', 'nome': 'Marina'},
      'itens': <dynamic>[],
      'historico': <dynamic>[],
    };

    final sem = OsDetalhe.deJson(base);
    expect(sem.estimativaInicial, isNull);
    expect(sem.estimativaSubstituidaEm, isNull);

    final com = OsDetalhe.deJson({
      ...base,
      'estimativa_inicial': 150,
      'estimativa_substituida_em': '2026-11-05T14:20:00Z',
    });
    expect(com.estimativaInicial, 150);
    expect(com.estimativaSubstituidaEm, DateTime.utc(2026, 11, 5, 14, 20));
  });

  testWidgets('O histórico mostra que o orçamento inicial foi substituído', (
    tester,
  ) async {
    await _abrirDetalhe(
      tester,
      _os(estimativaInicial: 150, substituidaEm: DateTime(2026, 11, 5, 14, 20)),
    );

    expect(find.text('Orçamento inicial substituído'), findsOneWidget);
    expect(
      find.text(
        'Estimativa de ${formatarMoeda(150)} trocada pelos itens da OS.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('O evento fica entre a criação e a mudança de status', (
    tester,
  ) async {
    await _abrirDetalhe(
      tester,
      _os(estimativaInicial: 150, substituidaEm: DateTime(2026, 11, 5, 14, 20)),
    );

    final troca = tester.getTopLeft(find.text('Orçamento inicial substituído'));
    final criada = tester.getTopLeft(find.text('OS criada'));
    final mudanca = tester.getTopLeft(find.text('Aberta → Em andamento'));

    expect(mudanca.dy, lessThan(troca.dy));
    expect(troca.dy, lessThan(criada.dy));
  });

  testWidgets('OS que nunca teve estimativa trocada não mostra o evento', (
    tester,
  ) async {
    await _abrirDetalhe(tester, _os());

    expect(find.text('Orçamento inicial substituído'), findsNothing);
    expect(find.text('OS criada'), findsOneWidget);
  });
}
