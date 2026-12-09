import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/widgets/rolagem_horizontal.dart';

Widget _lista({int quantidade = 12}) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      height: 48,
      child: RolagemHorizontal(
        children: [
          for (var i = 0; i < quantidade; i++)
            SizedBox(width: 100, child: Center(child: Text('Item $i'))),
        ],
      ),
    ),
  ),
);

const _direita = Key('rolagem-mais-direita');
const _esquerda = Key('rolagem-mais-esquerda');

void main() {
  testWidgets('Com itens escondidos à direita, mostra o indício à direita', (
    tester,
  ) async {
    await tester.pumpWidget(_lista());
    await tester.pumpAndSettle();

    expect(find.byKey(_direita), findsOneWidget);
    expect(find.byKey(_esquerda), findsNothing);
  });

  testWidgets('No fim da lista o indício passa para a esquerda', (
    tester,
  ) async {
    await tester.pumpWidget(_lista());
    await tester.pumpAndSettle();

    await tester.drag(find.byType(RolagemHorizontal), const Offset(-3000, 0));
    await tester.pumpAndSettle();

    expect(find.byKey(_direita), findsNothing);
    expect(find.byKey(_esquerda), findsOneWidget);
  });

  testWidgets('Quando tudo cabe na tela, não mostra indício', (tester) async {
    await tester.pumpWidget(_lista(quantidade: 3));
    await tester.pumpAndSettle();

    expect(find.byKey(_direita), findsNothing);
    expect(find.byKey(_esquerda), findsNothing);
  });
}
