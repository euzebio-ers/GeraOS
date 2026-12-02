import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/ordens_servico/domain/dados_item.dart';
import 'package:geraos/features/ordens_servico/domain/mensagem_os.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/os_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/ordens_servico/pdf/gerar_pdf_os.dart';
import 'package:geraos/features/organizacao/domain/dados_empresa.dart';

import '../../helpers/app_teste.dart';

OsDetalhe _os({StatusOs status = StatusOs.emAnalise}) => OsDetalhe(
  id: 'os-1',
  numero: 127,
  status: status,
  equipamento: 'iPhone 12',
  descricaoProblema: 'Tela trincada.',
  valorTotal: 60,
  criadoEm: DateTime(2026, 11, 4, 11, 5),
  cliente: const ClienteDaOs(
    id: 'c1',
    nome: 'Marina Costa',
    telefone: '+5571992341180',
  ),
  itens: const [
    ItemOs(
      id: 'i1',
      tipo: 'peca',
      descricao: 'Tela (conjunto)',
      quantidade: 1,
      valorUnitario: 320,
      trazidaPeloCliente: true,
    ),
    ItemOs(
      id: 'i2',
      tipo: 'servico',
      descricao: 'Mão de obra',
      quantidade: 1,
      valorUnitario: 60,
    ),
  ],
);

Future<OrdensServicoRepositoryFalso> _abrirDetalhe(
  WidgetTester tester,
  OsDetalhe os,
) async {
  final repositorio = OrdensServicoRepositoryFalso(
    ordens: [
      OsResumo(
        id: os.id,
        numero: os.numero,
        status: os.status,
        equipamento: os.equipamento,
        clienteNome: os.cliente.nome,
        criadoEm: os.criadoEm,
      ),
    ],
    detalhes: {os.id: os},
  );
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: true),
    ordensServicoRepository: repositorio,
  );
  await tester.tap(find.text('Ordens'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Marina Costa'));
  await tester.pumpAndSettle();
  return repositorio;
}

void main() {
  test('O subtotal da OS não conta a peça trazida pelo cliente', () {
    final os = _os();

    expect(os.itens.first.total, 320);
    expect(os.itens.first.valorCobrado, 0);
    expect(os.subtotal, 60);
  });

  test('ItemOs lê a marcação do banco e assume falso se ela não vier', () {
    final base = {
      'id': 'i1',
      'tipo': 'peca',
      'descricao': 'Tela',
      'quantidade': 1,
      'valor_unitario': 100,
    };

    expect(ItemOs.deJson(base).trazidaPeloCliente, isFalse);
    expect(
      ItemOs.deJson({...base, 'trazida_pelo_cliente': true}).trazidaPeloCliente,
      isTrue,
    );
  });

  test('DadosItem envia a marcação para o banco', () {
    const item = DadosItem(
      tipo: 'peca',
      descricao: 'Tela',
      quantidade: 1,
      valorUnitario: 100,
      trazidaPeloCliente: true,
    );

    expect(item.paraJson()['trazida_pelo_cliente'], isTrue);
  });

  test('A mensagem do WhatsApp mostra que a peça é do cliente', () {
    final texto = mensagemWhatsApp(
      _os(status: StatusOs.aguardandoAprovacao),
      empresa: 'TecFix Assistência',
    );

    expect(texto, contains('• Tela (conjunto): peça do cliente'));
    expect(texto, isNot(contains('320')));
    expect(texto, contains('• Mão de obra: '));
  });

  test('O PDF é gerado com peça trazida pelo cliente', () async {
    final bytes = await gerarPdfOs(
      os: _os(),
      empresa: const DadosEmpresa(nome: 'TecFix Assistência'),
      geradoEm: DateTime(2026, 11, 5, 10, 32),
    );

    expect(bytes, isNotEmpty);
  });

  testWidgets('A tela da OS mostra "peça do cliente" no lugar do valor', (
    tester,
  ) async {
    await _abrirDetalhe(tester, _os());

    expect(find.text('peça do cliente'), findsOneWidget);
    expect(find.text('Tela (conjunto)'), findsOneWidget);
  });

  testWidgets('Só peça pode ser marcada como trazida pelo cliente', (
    tester,
  ) async {
    final repositorio = await _abrirDetalhe(tester, _os());

    await tester.ensureVisible(find.text('Adicionar item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar item'));
    await tester.pumpAndSettle();

    // Começa em Serviço: a opção não aparece.
    expect(find.text('Peça trazida pelo cliente'), findsNothing);

    await tester.tap(find.text('Peça'));
    await tester.pumpAndSettle();
    expect(find.text('Peça trazida pelo cliente'), findsOneWidget);

    await tester.tap(find.text('Peça trazida pelo cliente'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descrição *'),
      'Bateria',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Valor unitário *'),
      '15000',
    );
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    final item = repositorio.itemSalvo!;
    expect(item.tipo, 'peca');
    expect(item.trazidaPeloCliente, isTrue);
  });
}
