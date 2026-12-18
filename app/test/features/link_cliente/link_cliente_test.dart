import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:geraos/core/router/rotas.dart';
import 'package:geraos/core/widgets/quadro_assinatura.dart';
import 'package:geraos/features/link_cliente/domain/link_cliente.dart';

import '../../helpers/app_teste.dart';

LinkCliente _link({
  SituacaoLink situacao = SituacaoLink.valido,
  FinalidadeLink finalidade = FinalidadeLink.aprovarOrcamento,
  bool temTermo = false,
}) => LinkCliente(
  temTermo: temTermo,
  termoAssinadoEm: temTermo ? DateTime(2026, 12, 10) : null,
  situacao: situacao,
  finalidade: finalidade,
  expiraEm: DateTime(2026, 12, 14, 18, 0),
  empresaNome: 'TecFix Assistência',
  documento: situacao != SituacaoLink.valido
      ? null
      : const DocumentoOs(
          numero: 3,
          cliente: 'Paulo Sérgio Dias',
          equipamento: 'Notebook Lenovo IdeaPad',
          descricaoProblema: 'Muito lento para ligar',
          diagnostico: 'HD com setores defeituosos.',
          valorTotal: 250,
          itens: [
            ItemDocumento(
              descricao: 'SSD 480 GB',
              tipo: 'peca',
              quantidade: 1,
              valorUnitario: 200,
            ),
            ItemDocumento(
              descricao: 'Instalação e backup',
              tipo: 'servico',
              quantidade: 1,
              valorUnitario: 50,
            ),
          ],
        ),
);

/// Abre o link como o cliente: sem login.
Future<LinkClienteRepositoryFalso> _abrir(
  WidgetTester tester,
  LinkCliente? link,
) async {
  final repositorio = LinkClienteRepositoryFalso(link: link);
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: false),
    linkClienteRepository: repositorio,
  );
  GoRouter.of(tester.element(find.byType(Scaffold).first))
      .go(Rotas.linkCliente('abc123'));
  await tester.pumpAndSettle();
  return repositorio;
}

/// Desenha um rabisco no quadro de assinatura.
Future<void> _assinar(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(QuadroAssinatura));
  await tester.pumpAndSettle();
  final gesto = await tester.startGesture(
    tester.getCenter(find.byType(QuadroAssinatura)) - const Offset(80, 0),
  );
  for (var i = 0; i < 6; i++) {
    await gesto.moveBy(Offset(25, i.isEven ? 12 : -12));
  }
  await gesto.up();
  await tester.pump();
}

final _declaracao = find.widgetWithText(
  CheckboxListTile,
  'Li e concordo com a declaração acima',
);

final _termo = find.widgetWithText(
  CheckboxListTile,
  'Aceito o termo de responsabilidade',
);

Future<void> _tocar(WidgetTester tester, Finder alvo) async {
  await tester.ensureVisible(alvo);
  await tester.pumpAndSettle();
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

void main() {
  test('O link válido traz a OS e os itens', () {
    final link = LinkCliente.deJson({
      'situacao': 'valido',
      'finalidade': 'assinar_entrega',
      'expira_em': '2026-12-14T21:00:00Z',
      'empresa': {'nome': 'TecFix Assistência', 'telefone': null},
      'documento': {
        'numero': 2,
        'cliente': 'Roberto Alves',
        'equipamento': 'Galaxy A54',
        'descricao_problema': 'Não carrega',
        'valor_total': 220,
        'itens': [
          {
            'descricao': 'Conector de carga',
            'tipo': 'peca',
            'quantidade': 1,
            'valor_unitario': 180,
            'trazida_pelo_cliente': false,
          },
        ],
      },
    });

    expect(link.finalidade, FinalidadeLink.assinarEntrega);
    expect(link.documento!.itens.single.total, 180);
  });

  test('A assinatura guardada vira traços de novo', () {
    final tracos = lerTracos('M10 20 L30 40 L50 45 M5 5 L6 6');

    expect(tracos.length, 2);
    expect(tracos.first.last, const Offset(50, 45));
  });

  testWidgets('O cliente vê o orçamento com os itens', (tester) async {
    await _abrir(tester, _link());

    expect(find.text('Aprovar o orçamento'), findsOneWidget);
    expect(find.text('SSD 480 GB'), findsOneWidget);
    expect(find.text('Instalação e backup'), findsOneWidget);
  });

  testWidgets('Sem assinar, o orçamento não é aprovado', (tester) async {
    final repositorio = await _abrir(tester, _link());

    await _tocar(tester, find.text('Aprovar e assinar'));

    expect(find.text('Assine no quadro antes de confirmar.'), findsOneWidget);
    expect(repositorio.resposta, isNull);
  });

  testWidgets('O cliente assina e aprova o orçamento', (tester) async {
    final repositorio = await _abrir(tester, _link());

    await _assinar(tester);
    await _tocar(tester, _declaracao);
    await _tocar(tester, find.text('Aprovar e assinar'));

    final resposta = repositorio.resposta!;
    expect(resposta.aprovado, isTrue);
    expect(resposta.nome, 'Paulo Sérgio Dias');
    expect(resposta.tracos, startsWith('M'));
    expect(resposta.termoTexto, isNull);
    expect(find.text('Orçamento aprovado!'), findsOneWidget);
  });

  testWidgets('Sem termo, o link oferece o termo e mostra o texto inteiro', (
    tester,
  ) async {
    await _abrir(tester, _link());

    expect(find.text('Termo de responsabilidade'), findsOneWidget);
    await _tocar(tester, find.text('Ler o termo completo'));

    expect(find.textContaining('TERMO DE RESPONSABILIDADE'), findsOneWidget);
    expect(find.textContaining('Cliente: Paulo Sérgio Dias'), findsOneWidget);
  });

  testWidgets('O cliente aprova e aceita o termo com uma assinatura só', (
    tester,
  ) async {
    final repositorio = await _abrir(tester, _link());

    await _tocar(tester, _termo);
    expect(
      find.text('Vale para esta resposta e para o termo.'),
      findsOneWidget,
    );
    await _assinar(tester);
    await _tocar(tester, _declaracao);
    await _tocar(tester, find.text('Aprovar e assinar'));

    final resposta = repositorio.resposta!;
    expect(resposta.aprovado, isTrue);
    expect(resposta.tracos, startsWith('M'));
    expect(resposta.termoTexto, contains('TERMO DE RESPONSABILIDADE'));
    expect(resposta.termoTexto, contains('TecFix Assistência'));
  });

  testWidgets('Na recusa, o termo não vai junto', (tester) async {
    final repositorio = await _abrir(tester, _link());

    await _tocar(tester, _termo);
    await _tocar(tester, find.text('Recusar orçamento'));
    await tester.tap(find.text('Recusar'));
    await tester.pumpAndSettle();

    expect(repositorio.resposta!.aprovado, isFalse);
    expect(repositorio.resposta!.termoTexto, isNull);
  });

  testWidgets('O cliente recusa o orçamento com um motivo', (tester) async {
    final repositorio = await _abrir(tester, _link());

    await _tocar(tester, find.text('Recusar orçamento'));
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      ),
      'Achei caro.',
    );
    await tester.tap(find.text('Recusar'));
    await tester.pumpAndSettle();

    expect(repositorio.resposta!.aprovado, isFalse);
    expect(repositorio.resposta!.observacao, 'Achei caro.');
    expect(find.text('Resposta enviada'), findsOneWidget);
  });

  testWidgets('A entrega é só assinada, sem aprovar ou recusar', (
    tester,
  ) async {
    final repositorio = await _abrir(
      tester,
      _link(finalidade: FinalidadeLink.assinarEntrega),
    );

    expect(find.text('Recusar orçamento'), findsNothing);
    await _assinar(tester);
    await _tocar(tester, _declaracao);
    await _tocar(tester, find.widgetWithText(FilledButton, 'Assinar'));

    expect(repositorio.resposta!.aprovado, isNull);
    expect(find.text('Assinatura registrada'), findsOneWidget);
  });

  testWidgets('Com o termo assinado, o cliente aprova sem desenhar', (
    tester,
  ) async {
    final repositorio = await _abrir(tester, _link(temTermo: true));

    expect(find.byType(QuadroAssinatura), findsNothing);
    expect(_termo, findsNothing);
    expect(
      find.textContaining('Não é preciso assinar de novo'),
      findsOneWidget,
    );
    await _tocar(tester, _declaracao);
    await _tocar(tester, find.text('Aprovar orçamento'));

    final resposta = repositorio.resposta!;
    expect(resposta.aprovado, isTrue);
    expect(resposta.tracos, isNull);
    expect(find.text('Orçamento aprovado!'), findsOneWidget);
  });

  testWidgets('O nome vem do cadastro e não pode ser trocado', (tester) async {
    await _abrir(tester, _link());

    final campo = tester.widget<TextField>(
      find.descendant(
        of: find.widgetWithText(TextFormField, 'Seu nome'),
        matching: find.byType(TextField),
      ),
    );
    expect(campo.readOnly, isTrue);
    expect(campo.controller!.text, 'Paulo Sérgio Dias');
  });

  testWidgets('Link usado avisa e não mostra a OS', (tester) async {
    await _abrir(tester, _link(situacao: SituacaoLink.usado));

    expect(find.text('Este link já foi usado'), findsOneWidget);
    expect(find.text('SSD 480 GB'), findsNothing);
  });

  testWidgets('Código que não existe avisa', (tester) async {
    await _abrir(tester, null);

    expect(find.text('Este link não existe'), findsOneWidget);
  });
}
