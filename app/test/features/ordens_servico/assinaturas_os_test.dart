import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/widgets/quadro_assinatura.dart';
import 'package:geraos/features/link_cliente/domain/link_cliente.dart';
import 'package:geraos/features/ordens_servico/domain/assinatura_os.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/os_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/regras_assinatura.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';

import '../../helpers/app_teste.dart';

OsDetalhe _os(
  StatusOs status, {
  String? telefone = '+5571992341180',
  List<AssinaturaOs> assinaturas = const [],
  bool comTermo = false,
}) => OsDetalhe(
  id: 'os-1',
  numero: 127,
  status: status,
  equipamento: 'iPhone 12',
  descricaoProblema: 'Tela trincada.',
  valorTotal: 380,
  criadoEm: DateTime(2026, 11, 4, 11, 5),
  cliente: ClienteDaOs(
    id: 'c1',
    nome: 'Marina Costa',
    telefone: telefone,
    termoNome: comTermo ? 'Marina Costa' : null,
    termoAssinatura: comTermo ? 'M10 20 L30 40 L50 45' : null,
    termoAssinadoEm: comTermo ? DateTime(2026, 11, 4, 11, 10) : null,
  ),
  itens: const [
    ItemOs(
      id: 'i1',
      tipo: 'peca',
      descricao: 'Tela (conjunto)',
      quantidade: 1,
      valorUnitario: 380,
    ),
  ],
  assinaturas: assinaturas,
);

final _aprovadaPeloLink = AssinaturaOs(
  momento: MomentoAssinatura.aprovacao,
  aprovado: true,
  nome: 'Marina Costa',
  tracos: 'M10 20 L30 40 L50 45',
  origem: 'link',
  assinadoEm: DateTime(2026, 11, 5, 10, 0),
);

/// Abre o detalhe da OS e devolve o repositório falso das assinaturas.
Future<AssinaturasRepositoryFalso> _abrir(
  WidgetTester tester,
  OsDetalhe detalhe,
) async {
  final assinaturas = AssinaturasRepositoryFalso();
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: true),
    ordensServicoRepository: OrdensServicoRepositoryFalso(
      ordens: [
        OsResumo(
          id: detalhe.id,
          numero: detalhe.numero,
          status: detalhe.status,
          equipamento: detalhe.equipamento,
          clienteNome: detalhe.cliente.nome,
          criadoEm: detalhe.criadoEm,
        ),
      ],
      detalhes: {detalhe.id: detalhe},
    ),
    assinaturasRepository: assinaturas,
  );
  await tester.tap(find.text('Ordens'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Marina Costa'));
  await tester.pumpAndSettle();
  return assinaturas;
}

Future<void> _tocar(WidgetTester tester, Finder alvo) async {
  await tester.ensureVisible(alvo);
  await tester.pumpAndSettle();
  await tester.tap(alvo);
  await tester.pumpAndSettle();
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

void main() {
  test('O link oferece só o que cabe no status da OS', () {
    expect(finalidadesDoLink(_os(StatusOs.aguardandoAprovacao)), [
      FinalidadeLink.aprovarOrcamento,
      FinalidadeLink.assinarEntrada,
    ]);
    expect(finalidadesDoLink(_os(StatusOs.pronta)), [
      FinalidadeLink.assinarEntrega,
    ]);
    expect(finalidadesDoLink(_os(StatusOs.cancelada)), isEmpty);
    expect(
      finalidadesDoLink(
        _os(StatusOs.aguardandoAprovacao, assinaturas: [_aprovadaPeloLink]),
      ),
      [FinalidadeLink.assinarEntrada],
    );
  });

  test('A mensagem do link chama pelo nome e traz o endereço', () {
    final texto = mensagemLinkCliente(
      _os(StatusOs.aguardandoAprovacao),
      finalidade: FinalidadeLink.aprovarOrcamento,
      link: 'https://geraos.vercel.app/assinar/abc123',
      expiraEm: DateTime(2026, 12, 14, 18),
      empresa: 'TecFix Assistência',
    );

    expect(texto, startsWith('Olá, Marina!'));
    expect(texto, contains('https://geraos.vercel.app/assinar/abc123'));
    expect(texto, contains('14/12/2026 18:00'));
    expect(texto, endsWith('TecFix Assistência'));
  });

  testWidgets('Enviar OS cria o link do orçamento e prepara a mensagem', (
    tester,
  ) async {
    final assinaturas = await _abrir(tester, _os(StatusOs.aguardandoAprovacao));

    await _tocar(tester, find.text('Enviar OS'));
    await _tocar(tester, find.text('Link para o cliente assinar'));
    await _tocar(tester, find.text('Aprovar o orçamento'));

    expect(assinaturas.finalidadeCriada, FinalidadeLink.aprovarOrcamento);
    expect(find.text('Link para Marina'), findsOneWidget);
    expect(find.textContaining('/assinar/abc123'), findsOneWidget);
  });

  testWidgets('Sem telefone, o link é copiado', (tester) async {
    final assinaturas = await _abrir(
      tester,
      _os(StatusOs.entregue, telefone: null),
    );

    await _tocar(tester, find.text('Enviar OS'));
    await _tocar(tester, find.text('Link para o cliente assinar'));

    expect(assinaturas.finalidadeCriada, FinalidadeLink.assinarEntrega);
    expect(
      find.text('Link copiado. Cole na conversa com o cliente.'),
      findsOneWidget,
    );
  });

  testWidgets('OS cancelada não tem link para assinar', (tester) async {
    await _abrir(tester, _os(StatusOs.cancelada));
    await _tocar(tester, find.text('Enviar OS'));

    final opcao = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Link para o cliente assinar'),
    );
    expect(opcao.enabled, isFalse);
  });

  testWidgets('O detalhe mostra quem aprovou e por onde', (tester) async {
    await _abrir(
      tester,
      _os(StatusOs.emAndamento, assinaturas: [_aprovadaPeloLink]),
    );

    await tester.ensureVisible(find.text('Orçamento aprovado'));
    expect(find.textContaining('Marina Costa · pelo link'), findsOneWidget);
    expect(find.byType(DesenhoAssinatura), findsOneWidget);
  });

  testWidgets('Sem assinar no quadro, o termo não é confirmado', (
    tester,
  ) async {
    final assinaturas = await _abrir(tester, _os(StatusOs.pronta));

    await _tocar(tester, find.text('Assinar termo de responsabilidade'));
    await _tocar(tester, find.text('Confirmar assinatura'));

    expect(find.text('Peça para o cliente assinar no quadro.'), findsOneWidget);
    expect(assinaturas.termo, isNull);
  });

  testWidgets('O cliente assina o termo de responsabilidade no balcão', (
    tester,
  ) async {
    final assinaturas = await _abrir(tester, _os(StatusOs.aberta));

    await _tocar(tester, find.text('Assinar termo de responsabilidade'));
    expect(find.textContaining('TERMO DE RESPONSABILIDADE'), findsOneWidget);
    await _assinar(tester);
    await _tocar(tester, find.byType(Checkbox));
    await _tocar(tester, find.text('Confirmar assinatura'));

    final termo = assinaturas.termo!;
    expect(termo.clienteId, 'c1');
    expect(termo.nome, 'Marina Costa');
    expect(termo.tracos, startsWith('M'));
    expect(termo.texto, contains('Marina Costa'));
    expect(find.text('Termo assinado.'), findsOneWidget);
  });

  testWidgets(
    'Com o termo assinado, o detalhe mostra o termo e não pede outro',
    (tester) async {
      await _abrir(tester, _os(StatusOs.pronta, comTermo: true));

      await tester.ensureVisible(
        find.text('Termo de responsabilidade assinado'),
      );
      expect(find.text('Assinar termo de responsabilidade'), findsNothing);
      expect(find.byType(DesenhoAssinatura), findsOneWidget);
    },
  );
}
