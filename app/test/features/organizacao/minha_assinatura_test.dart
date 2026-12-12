import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/widgets/quadro_assinatura.dart';
import 'package:geraos/features/organizacao/domain/membro_atual.dart';

import '../../helpers/app_teste.dart';

const _tecnico = MembroAtual(
  id: 'm2',
  nome: 'Rafael Moura',
  ehAdmin: false,
  organizacaoId: 'o1',
  nomeOrganizacao: 'TecFix Assistência',
);

/// Abre Ajustes > Minha assinatura como técnico.
Future<MinhaAssinaturaRepositoryFalso> _abrir(
  WidgetTester tester, {
  String? assinatura,
}) async {
  final repositorio = MinhaAssinaturaRepositoryFalso(assinatura: assinatura);
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: true),
    organizacao: EstadoOrganizacaoFalso(membro: _tecnico),
    minhaAssinaturaRepository: repositorio,
  );
  await tester.tap(find.text('Mais'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Minha assinatura'));
  await tester.pumpAndSettle();
  return repositorio;
}

/// Desenha um rabisco no quadro de assinatura.
Future<void> _assinar(WidgetTester tester) async {
  final gesto = await tester.startGesture(
    tester.getCenter(find.byType(QuadroAssinatura)) - const Offset(80, 0),
  );
  for (var i = 0; i < 6; i++) {
    await gesto.moveBy(Offset(25, i.isEven ? 12 : -12));
  }
  await gesto.up();
  await tester.pump();
}

void main() {
  testWidgets('O técnico também vê Minha assinatura nos Ajustes', (
    tester,
  ) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: EstadoOrganizacaoFalso(membro: _tecnico),
    );
    await tester.tap(find.text('Mais'));
    await tester.pumpAndSettle();

    expect(find.text('Minha assinatura'), findsOneWidget);
  });

  testWidgets('Sem assinar, nada é salvo', (tester) async {
    final repositorio = await _abrir(tester);

    await tester.tap(find.text('Salvar assinatura'));
    await tester.pumpAndSettle();

    expect(find.text('Assine no quadro antes de salvar.'), findsOneWidget);
    expect(repositorio.salvamentos, 0);
  });

  testWidgets('Assina, salva e passa a ver o desenho', (tester) async {
    final repositorio = await _abrir(tester);

    await _assinar(tester);
    await tester.tap(find.text('Salvar assinatura'));
    await tester.pumpAndSettle();

    expect(repositorio.assinatura, startsWith('M'));
    expect(find.byType(DesenhoAssinatura), findsOneWidget);
    expect(find.text('Assinar de novo'), findsOneWidget);
    expect(find.text('Assinatura salva.'), findsOneWidget);
  });

  testWidgets('Assinar de novo e cancelar mantém a assinatura', (tester) async {
    final repositorio = await _abrir(
      tester,
      assinatura: 'M10 20 L30 40 L50 45',
    );

    await tester.tap(find.text('Assinar de novo'));
    await tester.pumpAndSettle();
    expect(find.byType(QuadroAssinatura), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(find.byType(DesenhoAssinatura), findsOneWidget);
    expect(repositorio.salvamentos, 0);
  });

  testWidgets('Apagar a assinatura volta para o quadro vazio', (tester) async {
    final repositorio = await _abrir(
      tester,
      assinatura: 'M10 20 L30 40 L50 45',
    );

    await tester.tap(find.text('Apagar assinatura'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();

    expect(repositorio.assinatura, isNull);
    expect(repositorio.salvamentos, 1);
    expect(find.byType(QuadroAssinatura), findsOneWidget);
    expect(find.text('Assinatura apagada.'), findsOneWidget);
  });
}
