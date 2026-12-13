import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/avisos/domain/aviso.dart';
import 'package:geraos/features/avisos/presentation/avisos_page.dart';
import 'package:geraos/features/ordens_servico/domain/assinatura_os.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/organizacao/domain/membro_atual.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/app_teste.dart';

const _admin = MembroAtual(
  id: 'm1',
  nome: 'Euzébio Souza',
  ehAdmin: true,
  organizacaoId: 'o1',
  nomeOrganizacao: 'TecFix Assistência',
);

final _aprovado = Aviso(
  osId: 'os-3',
  numero: 3,
  cliente: 'Paulo Sérgio Dias',
  equipamento: 'Notebook Lenovo',
  momento: MomentoAssinatura.aprovacao,
  aprovado: true,
  assinadoEm: DateTime(2026, 12, 12, 14, 30),
  novo: true,
);

final _recusado = Aviso(
  osId: 'os-5',
  numero: 5,
  cliente: 'Paula Reis',
  equipamento: 'Galaxy A05',
  momento: MomentoAssinatura.aprovacao,
  aprovado: false,
  observacao: 'Achei caro.',
  assinadoEm: DateTime(2026, 12, 12, 10, 0),
  novo: true,
);

final _entrada = Aviso(
  osId: 'os-7',
  numero: 7,
  cliente: 'Roberto Alves',
  equipamento: 'Galaxy A54',
  momento: MomentoAssinatura.entrada,
  assinadoEm: DateTime(2026, 12, 11, 9, 0),
);

final _detalhe = OsDetalhe(
  id: 'os-3',
  numero: 3,
  status: StatusOs.emAndamento,
  equipamento: 'Notebook Lenovo',
  descricaoProblema: 'Muito lento.',
  criadoEm: DateTime(2026, 12, 10, 9, 0),
  cliente: const ClienteDaOs(id: 'c1', nome: 'Paulo Sérgio Dias'),
);

/// Abre o Início e, se pedir, toca no sino para abrir os avisos.
Future<AvisosRepositoryFalso> _abrir(
  WidgetTester tester, {
  List<Aviso> avisos = const [],
  bool abrirAvisos = true,
}) async {
  final repositorio = AvisosRepositoryFalso(avisos: [...avisos]);
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: true),
    organizacao: EstadoOrganizacaoFalso(membro: _admin),
    ordensServicoRepository: OrdensServicoRepositoryFalso(
      detalhes: {_detalhe.id: _detalhe},
    ),
    avisosRepository: repositorio,
  );
  if (abrirAvisos) {
    await tester.tap(find.byKey(const Key('sino-avisos')));
    await tester.pumpAndSettle();
  }
  return repositorio;
}

Finder _numeroNoSino(String numero) => find.descendant(
  of: find.byKey(const Key('sino-avisos')),
  matching: find.text(numero),
);

void main() {
  test('O aviso vem do banco com o título certo', () {
    final aviso = Aviso.deJson({
      'os_id': 'os-5',
      'numero': 5,
      'cliente': 'Paula Reis',
      'equipamento': 'Galaxy A05',
      'momento': 'aprovacao',
      'aprovado': false,
      'observacao': 'Achei caro.',
      'assinado_em': '2026-12-12T13:00:00Z',
      'novo': true,
    });

    expect(aviso.titulo, 'Orçamento recusado');
    expect(aviso.recusado, isTrue);
    expect(aviso.novo, isTrue);
  });

  test('O tempo aparece como nas notificações do celular', () {
    final agora = DateTime(2026, 12, 12, 20, 0);
    String ha(Duration tempo) =>
        haQuantoTempo(agora.subtract(tempo), agora: agora);

    expect(ha(const Duration(seconds: 30)), 'agora');
    expect(ha(const Duration(minutes: 5)), 'há 5 min');
    expect(ha(const Duration(hours: 3)), 'há 3 h');
    expect(ha(const Duration(hours: 30)), 'ontem');
    expect(ha(const Duration(days: 3)), 'há 3 dias');
    expect(ha(const Duration(days: 10)), '02/12/2026');
  });

  testWidgets('Sem avisos, a tela explica o que vai aparecer', (tester) async {
    final repositorio = await _abrir(tester);

    expect(find.text('Avisos'), findsOneWidget);
    expect(find.textContaining('Nenhum aviso por enquanto'), findsOneWidget);
    expect(repositorio.marcacoes, 0);
  });

  testWidgets('Os novos aparecem no topo e, ao abrir, viram vistos', (
    tester,
  ) async {
    final repositorio = await _abrir(
      tester,
      avisos: [_aprovado, _recusado],
      abrirAvisos: false,
    );
    expect(_numeroNoSino('2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sino-avisos')));
    await tester.pumpAndSettle();

    expect(find.text('Novos'), findsOneWidget);
    expect(find.text('Paulo Sérgio Dias aprovou o orçamento.'), findsOneWidget);
    expect(find.text('Paula Reis recusou o orçamento.'), findsOneWidget);
    expect(find.text('Motivo: Achei caro.'), findsOneWidget);
    expect(repositorio.marcacoes, 1);

    GoRouter.of(tester.element(find.byType(AvisosPage))).pop();
    await tester.pumpAndSettle();
    expect(_numeroNoSino('2'), findsNothing);
  });

  testWidgets('O filtro separa orçamentos e assinaturas', (tester) async {
    await _abrir(tester, avisos: [_aprovado, _entrada]);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Assinaturas'));
    await tester.pumpAndSettle();

    expect(find.text('Entrada assinada pelo link'), findsOneWidget);
    expect(find.text('Orçamento aprovado'), findsNothing);
  });

  testWidgets('Tocar no aviso abre a OS', (tester) async {
    await _abrir(tester, avisos: [_aprovado]);

    await tester.tap(find.text('Orçamento aprovado'));
    await tester.pumpAndSettle();

    expect(find.text('OS #0003'), findsWidgets);
  });
}
