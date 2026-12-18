import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/widgets/logo_geraos.dart';

import '../helpers/app_teste.dart';

/// Quanto do desenho do logo já apareceu (1 = completo).
double _progresso(WidgetTester tester) {
  final pintura = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(LogoGeraOS),
      matching: find.byType(CustomPaint),
    ),
  );
  return (pintura.painter! as PintorLogo).progresso;
}

void main() {
  testWidgets('O login mostra o logo e termina a animação', (tester) async {
    await montarApp(tester, EstadoAutenticacaoFalso(logado: false));

    expect(find.byType(LogoGeraOS), findsOneWidget);
    expect(_progresso(tester), 1);
  });

  testWidgets('No computador, o logo fica ao lado do nome GeraOS', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await montarApp(tester, EstadoAutenticacaoFalso(logado: true));

    expect(find.byType(LogoGeraOS), findsOneWidget);
    expect(
      tester.getCenter(find.byType(LogoGeraOS)).dx,
      lessThan(tester.getCenter(find.text('GeraOS')).dx),
    );
  });

  testWidgets('Sem animações no aparelho, o logo já aparece pronto', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: LogoGeraOS(tamanho: 72, animado: true)),
        ),
      ),
    );

    expect(_progresso(tester), 1);
  });
}
