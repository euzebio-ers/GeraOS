import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/formatting/busca.dart';
import 'package:geraos/core/widgets/campo_autocompletar.dart';

const _nomes = ['João Lima', 'Joana Souza', 'Marina Costa'];

class _Exemplo extends StatefulWidget {
  const _Exemplo({required this.escolhidos, required this.focoOutro});

  final List<String> escolhidos;
  final FocusNode focoOutro;

  @override
  State<_Exemplo> createState() => _ExemploState();
}

class _ExemploState extends State<_Exemplo> {
  final _controlador = TextEditingController();
  final _foco = FocusNode();
  final _outro = TextEditingController();

  @override
  void dispose() {
    _controlador.dispose();
    _foco.dispose();
    _outro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            CampoAutocompletar<String>(
              controller: _controlador,
              focusNode: _foco,
              opcoes: (texto) => texto.trim().isEmpty
                  ? const <String>[]
                  : _nomes.where(
                      (nome) => paraBusca(nome).contains(paraBusca(texto)),
                    ),
              textoDaOpcao: (nome) => nome,
              construirOpcao: (context, nome, destacada) =>
                  ListTile(title: Text(nome)),
              aoEscolher: widget.escolhidos.add,
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            TextField(
              controller: _outro,
              focusNode: widget.focoOutro,
              decoration: const InputDecoration(labelText: 'Outro'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<(List<String>, FocusNode)> _montar(WidgetTester tester) async {
  final escolhidos = <String>[];
  final focoOutro = FocusNode();
  addTearDown(focoOutro.dispose);
  await tester.pumpWidget(
    _Exemplo(escolhidos: escolhidos, focoOutro: focoOutro),
  );
  return (escolhidos, focoOutro);
}

void main() {
  testWidgets('As sugestões aparecem desde a primeira letra', (tester) async {
    await _montar(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'j');
    await tester.pumpAndSettle();

    expect(find.text('João Lima'), findsOneWidget);
    expect(find.text('Joana Souza'), findsOneWidget);
    expect(find.text('Marina Costa'), findsNothing);
  });

  testWidgets('A seta muda a sugestão e o Enter escolhe a destacada', (
    tester,
  ) async {
    final (escolhidos, _) = await _montar(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'jo');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(escolhidos, ['Joana Souza']);
  });

  testWidgets('Esc fecha a lista e o Tab segue para o próximo campo', (
    tester,
  ) async {
    final (escolhidos, focoOutro) = await _montar(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'jo');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    expect(escolhidos, isEmpty);
    expect(focoOutro.hasFocus, isTrue);
  });

  testWidgets('Sem sugestões, o Tab segue para o próximo campo', (
    tester,
  ) async {
    final (escolhidos, focoOutro) = await _montar(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'zzz');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    expect(escolhidos, isEmpty);
    expect(focoOutro.hasFocus, isTrue);
  });

  testWidgets('Com a lista aberta, o Tab não escolhe nada e segue', (
    tester,
  ) async {
    final (escolhidos, focoOutro) = await _montar(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'jo');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    expect(escolhidos, isEmpty);
    expect(focoOutro.hasFocus, isTrue);
  });

  testWidgets('A lista rola para mostrar a sugestão destacada', (tester) async {
    final controlador = TextEditingController();
    final foco = FocusNode();
    addTearDown(controlador.dispose);
    addTearDown(foco.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: CampoAutocompletar<String>(
              controller: controlador,
              focusNode: foco,
              opcoes: (texto) => [for (var i = 1; i <= 12; i++) 'Item $i'],
              textoDaOpcao: (nome) => nome,
              construirOpcao: (context, nome, destacada) =>
                  ListTile(title: Text(nome)),
              aoEscolher: (_) {},
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'item');
    await tester.pumpAndSettle();
    for (var i = 0; i < 10; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }

    final rolagem = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(rolagem.position.pixels, greaterThan(0));
  });
}
