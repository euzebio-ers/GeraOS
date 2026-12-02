import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/os_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/ordens_servico/pdf/gerar_pdf_os.dart';
import 'package:geraos/features/organizacao/domain/dados_empresa.dart';

import '../../helpers/app_teste.dart';

OsDetalhe _os({
  StatusOs status = StatusOs.emAnalise,
  bool temGarantia = true,
}) => OsDetalhe(
  id: 'os-1',
  numero: 127,
  status: status,
  equipamento: 'iPhone 12',
  descricaoProblema: 'Tela trincada.',
  temGarantia: temGarantia,
  criadoEm: DateTime(2026, 11, 4, 11, 5),
  cliente: const ClienteDaOs(
    id: 'c1',
    nome: 'Marina Costa',
    telefone: '+5571992341180',
  ),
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
  test('A OS tem garantia por padrão, e lê o valor do banco', () {
    final base = {
      'id': 'os-1',
      'numero': 1,
      'status': 'aberta',
      'equipamento': 'iPhone 12',
      'descricao_problema': 'Tela trincada.',
      'criado_em': '2026-11-04T11:05:00Z',
      'cliente': {'id': 'c1', 'nome': 'Marina'},
      'itens': <dynamic>[],
      'historico': <dynamic>[],
    };

    expect(OsDetalhe.deJson(base).temGarantia, isTrue);
    expect(
      OsDetalhe.deJson({...base, 'tem_garantia': false}).temGarantia,
      isFalse,
    );
  });

  test('O PDF é gerado com e sem garantia', () async {
    const empresa = DadosEmpresa(
      nome: 'TecFix Assistência',
      termosGarantia: 'Garantia de 90 dias para o serviço executado.',
    );

    for (final temGarantia in [true, false]) {
      final bytes = await gerarPdfOs(
        os: _os(temGarantia: temGarantia),
        empresa: empresa,
        geradoEm: DateTime(2026, 11, 5, 10, 32),
      );
      expect(bytes, isNotEmpty);
    }
  });

  testWidgets('A tela da OS mostra a chave "Com garantia" ligada', (
    tester,
  ) async {
    await _abrirDetalhe(tester, _os());
    await tester.ensureVisible(find.text('Com garantia'));
    await tester.pumpAndSettle();

    final chave = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(chave.value, isTrue);
  });

  testWidgets('Desligar a chave salva a OS como sem garantia', (tester) async {
    final repositorio = await _abrirDetalhe(tester, _os());

    await tester.ensureVisible(find.text('Com garantia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Com garantia'));
    await tester.pumpAndSettle();

    expect(repositorio.garantiaSalva, isFalse);
  });

  testWidgets('OS entregue mostra a garantia, mas não deixa mudar', (
    tester,
  ) async {
    await _abrirDetalhe(tester, _os(status: StatusOs.entregue));
    await tester.ensureVisible(find.text('Com garantia'));
    await tester.pumpAndSettle();

    final chave = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(chave.onChanged, isNull);
  });

  testWidgets('O aviso de garantia salva some em poucos segundos', (
    tester,
  ) async {
    await _abrirDetalhe(tester, _os());
    await tester.ensureVisible(find.text('Com garantia'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Com garantia'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('OS sem garantia.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 3500));
    await tester.pumpAndSettle();
    expect(find.text('OS sem garantia.'), findsNothing);
  });

  testWidgets('Em tela larga o aviso não cobre os botões de baixo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _abrirDetalhe(tester, _os());
    await tester.ensureVisible(find.text('Com garantia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Com garantia'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final aviso = tester.getRect(find.text('OS sem garantia.'));
    final botao = tester.getRect(find.text('Mudar status'));
    expect(aviso.bottom, lessThanOrEqualTo(botao.top));
  });
}
