import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/ajuda/topicos_ajuda.dart';
import 'package:geraos/features/ajuda/tutorial_page.dart';

import '../../helpers/app_teste.dart';

void main() {
  test('Todo passo do tutorial tem título e texto', () {
    for (final passo in passosTutorial) {
      expect(passo.titulo, isNotEmpty);
      expect(passo.texto, isNotEmpty);
    }
  });

  testWidgets('No primeiro acesso, o tutorial aparece antes da Início', (
    tester,
  ) async {
    final preferencias = await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      tutorialVisto: false,
    );

    expect(find.text('Bem-vindo ao GeraOS'), findsOneWidget);

    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    expect(find.text('Crie a OS em segundos'), findsOneWidget);

    await tester.tap(find.text('Pular'));
    await tester.pumpAndSettle();

    expect(find.text('Hoje na bancada'), findsOneWidget);
    expect(preferencias.getBool('tutorial_visto'), isTrue);
  });

  testWidgets('O último passo termina em Começar', (tester) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      tutorialVisto: false,
    );

    for (var i = 1; i < passosTutorial.length; i++) {
      await tester.tap(find.text('Próximo'));
      await tester.pumpAndSettle();
    }
    expect(find.text(passosTutorial.last.titulo), findsOneWidget);

    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();

    expect(find.text('Hoje na bancada'), findsOneWidget);
  });

  testWidgets('O "Saiba mais" abre a ajuda do assunto', (tester) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      tutorialVisto: false,
    );

    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saiba mais'));
    await tester.pumpAndSettle();

    expect(find.text(TopicoAjuda.criarOs.paragrafos.first), findsOneWidget);
  });

  test('O passo de criar a OS abre a ajuda de criar a OS', () {
    final passo = passosTutorial.firstWhere(
      (passo) => passo.titulo == 'Crie a OS em segundos',
    );
    expect(passo.saibaMais, TopicoAjuda.criarOs);
  });

  testWidgets('Dá para rever o tutorial em Ajustes', (tester) async {
    await montarApp(tester, EstadoAutenticacaoFalso(logado: true));

    await tester.tap(find.text('Mais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Como usar o GeraOS'));
    await tester.pumpAndSettle();

    expect(find.text('Bem-vindo ao GeraOS'), findsOneWidget);

    await tester.tap(find.text('Pular'));
    await tester.pumpAndSettle();

    expect(find.text('Como usar o GeraOS'), findsOneWidget);
  });
}
