import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/widgets/rolagem_horizontal.dart';

/// 12 itens de 100 px numa tela de 800 px: sobram itens à direita.
Widget _lista({ValueChanged<int>? aoTocar}) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      height: 48,
      child: RolagemHorizontal(
        children: [
          for (var i = 0; i < 12; i++)
            Builder(
              builder: (contexto) => SizedBox(
                width: 100,
                child: TextButton(
                  onPressed: () => RolagemHorizontal.centralizar(contexto),
                  child: Text('Item $i'),
                ),
              ),
            ),
        ],
      ),
    ),
  ),
);

double _posicao(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

void main() {
  testWidgets('Tocar na seta da direita anda a lista', (tester) async {
    await tester.pumpWidget(_lista());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('rolagem-mais-direita')));
    await tester.pumpAndSettle();

    expect(_posicao(tester), greaterThan(0));
    expect(find.byKey(const Key('rolagem-mais-esquerda')), findsOneWidget);
  });

  testWidgets('A seta da esquerda volta a lista', (tester) async {
    await tester.pumpWidget(_lista());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('rolagem-mais-direita')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rolagem-mais-esquerda')));
    await tester.pumpAndSettle();

    expect(_posicao(tester), 0);
  });

  testWidgets('Tocar num item o leva para o meio da lista', (tester) async {
    await tester.pumpWidget(_lista());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Item 6'));
    await tester.pumpAndSettle();

    final centroItem = tester.getCenter(find.text('Item 6')).dx;
    final centroLista = tester.getCenter(find.byType(RolagemHorizontal)).dx;
    expect((centroItem - centroLista).abs(), lessThan(2));
  });
}
