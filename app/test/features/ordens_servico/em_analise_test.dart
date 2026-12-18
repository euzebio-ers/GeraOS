import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/theme/cores_geraos.dart';
import 'package:geraos/features/ordens_servico/domain/filtro_status.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';

import 'acoes_os_test.dart' show abrirDetalhe;

Finder _naFolha(String texto) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(texto));

void main() {
  test('Pendente é só a OS aberta; Em análise tem nome e filtro próprios', () {
    expect(StatusOs.aberta.rotulo, 'Pendente');
    expect(StatusOs.emAnalise.rotulo, 'Em análise');

    final contagem = {
      StatusOs.aberta: 2,
      StatusOs.emAnalise: 3,
      StatusOs.pronta: 1,
    };
    expect(FiltroStatus.pendente.contar(contagem), 2);
    expect(FiltroStatus.emAnalise.contar(contagem), 3);
    expect(FiltroStatus.todas.contar(contagem), 6);
  });

  test('Em análise tem uma cor diferente da de Pendente', () {
    for (final cores in [CoresGeraOs.claro, CoresGeraOs.escuro]) {
      expect(
        StatusOs.emAnalise.cor(cores).fundo,
        isNot(StatusOs.aberta.cor(cores).fundo),
      );
    }
  });

  test('Da OS aberta dá para pular direto para as etapas seguintes', () {
    expect(
      StatusOs.aberta.proximos.toSet(),
      equals({
        StatusOs.emAnalise,
        StatusOs.aguardandoAprovacao,
        StatusOs.emAndamento,
        StatusOs.cancelada,
      }),
    );
    expect(StatusOs.aberta.proximos, isNot(contains(StatusOs.pronta)));
  });

  test('Em análise continua levando ao orçamento e ao conserto', () {
    expect(
      StatusOs.emAnalise.proximos.toSet(),
      equals({
        StatusOs.aguardandoAprovacao,
        StatusOs.emAndamento,
        StatusOs.cancelada,
      }),
    );
  });

  testWidgets('Mudar status da OS aberta oferece os caminhos novos', (
    tester,
  ) async {
    final repositorio = await abrirDetalhe(tester, StatusOs.aberta);

    await tester.tap(find.text('Mudar status'));
    await tester.pumpAndSettle();

    expect(_naFolha('Em análise'), findsOneWidget);
    expect(_naFolha('Aguardando aprovação'), findsOneWidget);
    expect(_naFolha('Em andamento'), findsOneWidget);
    expect(_naFolha('Pronta p/ retirar'), findsNothing);

    expect(
      _naFolha('Sem aprovação pelo link: pede como o cliente aprovou'),
      findsOneWidget,
    );
    await tester.tap(_naFolha('Em andamento'));
    await tester.pumpAndSettle();

    expect(find.text('Começar sem aprovação pelo link'), findsOneWidget);
    await tester.tap(find.text('Começar serviço'));
    await tester.pumpAndSettle();
    expect(repositorio.statusAlterado, isNull);

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      ),
      'Aprovou no balcão',
    );
    await tester.tap(find.text('Começar serviço'));
    await tester.pumpAndSettle();

    expect(repositorio.statusAlterado, StatusOs.emAndamento);
    expect(repositorio.motivo, 'Aprovou no balcão');
  });
}
