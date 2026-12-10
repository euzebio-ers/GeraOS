import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_teste.dart';

void main() {
  testWidgets('No computador, tocar em GeraOS volta para a Início', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await montarApp(tester, EstadoAutenticacaoFalso(logado: true));

    await tester.tap(find.text('Clientes'));
    await tester.pumpAndSettle();
    expect(find.text('Hoje na bancada'), findsNothing);

    await tester.tap(find.byTooltip('Ir para o início'));
    await tester.pumpAndSettle();

    expect(find.text('Hoje na bancada'), findsOneWidget);
  });
}
