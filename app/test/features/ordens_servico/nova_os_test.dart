import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/formatting/moeda.dart';
import 'package:geraos/features/clientes/domain/cliente_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/nova_os.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/ordens_servico/domain/sugestoes_equipamento.dart';

import '../../helpers/app_teste.dart';

/// Detalhe que o app abre depois de criar a OS.
final _detalheCriado = OsDetalhe(
  id: 'os-teste',
  numero: 42,
  status: StatusOs.aberta,
  equipamento: 'Notebook Dell',
  descricaoProblema: 'Não liga',
  criadoEm: DateTime(2026, 11, 4),
  cliente: const ClienteDaOs(id: 'c-novo', nome: 'Fernanda Rocha'),
);

/// Abre a Nova OS pelo botão "Criar OS" da Início.
Future<OrdensServicoRepositoryFalso> abrirNovaOs(
  WidgetTester tester, {
  List<ClienteResumo> clientes = const [],
  List<SugestaoEquipamento> sugestoes = const [],
}) async {
  final repositorio = OrdensServicoRepositoryFalso(
    detalhes: {'os-teste': _detalheCriado},
    sugestoes: sugestoes,
  );
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: true),
    clientesRepository: ClientesRepositoryFalso(clientes: clientes),
    ordensServicoRepository: repositorio,
  );
  await tester.tap(find.text('Criar OS'));
  await tester.pumpAndSettle();
  return repositorio;
}

Future<void> preencherCampo(WidgetTester tester, String rotulo, String texto) =>
    tester.enterText(find.widgetWithText(TextFormField, rotulo), texto);

/// O botão fica no fim do formulário: rola até ele antes de tocar.
Future<void> tocarCriarOs(WidgetTester tester) async {
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Criar OS'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Criar OS'));
  await tester.pumpAndSettle();
}

void main() {
  group('textoParaValor', () {
    test('entende os formatos brasileiros', () {
      expect(textoParaValor('150'), 150);
      expect(textoParaValor('150,00'), 150);
      expect(textoParaValor('R\$ 1.500,50'), 1500.5);
      expect(textoParaValor('1.500'), 1500);
    });

    test('recusa o que não é valor', () {
      expect(textoParaValor(''), isNull);
      expect(textoParaValor('abc'), isNull);
    });
  });

  test('NovaOs só envia os parâmetros preenchidos', () {
    const os = NovaOs(
      equipamento: 'iPhone 12',
      descricaoProblema: 'Tela quebrada',
      clienteId: 'c1',
    );

    final parametros = os.paraParametros();
    expect(parametros['p_cliente_id'], 'c1');
    expect(parametros.containsKey('p_cliente_nome'), isFalse);
    expect(parametros.containsKey('p_valor_estimado'), isFalse);
  });

  testWidgets('Campos obrigatórios são conferidos antes de enviar', (
    tester,
  ) async {
    final repositorio = await abrirNovaOs(tester);

    await tocarCriarOs(tester);

    expect(find.text('Informe o nome do cliente.'), findsOneWidget);
    expect(
      find.text('Informe o aparelho, a marca e o modelo.'),
      findsOneWidget,
    );
    expect(repositorio.criada, isNull);
  });

  testWidgets('OS com cliente novo e valor estimado', (tester) async {
    final repositorio = await abrirNovaOs(tester);

    await preencherCampo(tester, 'Nome completo *', 'Fernanda Rocha');
    await preencherCampo(tester, 'WhatsApp / telefone com DDD', '71984550912');
    await preencherCampo(tester, 'Aparelho, marca e modelo *', 'Notebook Dell');
    await preencherCampo(tester, 'Defeito relatado *', 'Não liga');
    await preencherCampo(tester, 'Valor estimado (R\$)', '150,00');
    await tocarCriarOs(tester);

    final os = repositorio.criada!;
    expect(os.clienteId, isNull);
    expect(os.clienteNome, 'Fernanda Rocha');
    expect(os.clienteTelefone, '+5571984550912');
    expect(os.valorEstimado, 150);
    expect(find.text('OS #0042'), findsOneWidget);
  });

  testWidgets('OS com cliente escolhido na busca', (tester) async {
    final repositorio = await abrirNovaOs(
      tester,
      clientes: const [
        ClienteResumo(
          id: 'c2',
          nome: 'Marina Costa',
          telefone: '+5571992341180',
        ),
      ],
    );

    await preencherCampo(tester, 'Nome completo *', 'Mar');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marina Costa'));
    await tester.pumpAndSettle();

    // O cliente escolhido aparece num cartão, com a opção de trocar.
    expect(find.text('Trocar'), findsOneWidget);

    await preencherCampo(tester, 'Aparelho, marca e modelo *', 'iPhone 12');
    await preencherCampo(tester, 'Defeito relatado *', 'Tela quebrada');
    await tocarCriarOs(tester);

    final os = repositorio.criada!;
    expect(os.clienteId, 'c2');
    expect(os.clienteNome, isNull);
  });

  testWidgets('O nome do cliente é achado sem acento', (tester) async {
    await abrirNovaOs(
      tester,
      clientes: const [
        ClienteResumo(id: 'c3', nome: 'João Lima', telefone: '+5571992341180'),
      ],
    );

    await preencherCampo(tester, 'Nome completo *', 'joao');
    await tester.pumpAndSettle();
    await tester.tap(find.text('João Lima'));
    await tester.pumpAndSettle();

    expect(find.text('Trocar'), findsOneWidget);
  });

  testWidgets('Enter escolhe a primeira sugestão de cliente', (tester) async {
    await abrirNovaOs(
      tester,
      clientes: const [
        ClienteResumo(id: 'c4', nome: 'Marina Costa'),
        ClienteResumo(id: 'c5', nome: 'Mariana Souza'),
      ],
    );

    await preencherCampo(tester, 'Nome completo *', 'Mar');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text('Trocar'), findsOneWidget);
    expect(find.text('Marina Costa'), findsOneWidget);
    expect(find.text('Mariana Souza'), findsNothing);
  });

  testWidgets('Seta para baixo e Enter escolhem a segunda sugestão', (
    tester,
  ) async {
    await abrirNovaOs(
      tester,
      clientes: const [
        ClienteResumo(id: 'c4', nome: 'Marina Costa'),
        ClienteResumo(id: 'c5', nome: 'Mariana Souza'),
      ],
    );

    await preencherCampo(tester, 'Nome completo *', 'Mar');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text('Trocar'), findsOneWidget);
    expect(find.text('Mariana Souza'), findsOneWidget);
    expect(find.text('Marina Costa'), findsNothing);
  });

  testWidgets('Tab não escolhe a sugestão: só segue com o que foi digitado', (
    tester,
  ) async {
    await abrirNovaOs(
      tester,
      clientes: const [ClienteResumo(id: 'c4', nome: 'Marina Costa')],
    );

    await preencherCampo(tester, 'Nome completo *', 'Mar');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    expect(find.text('Trocar'), findsNothing);
    final campo = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Nome completo *'),
    );
    expect(campo.controller!.text, 'Mar');
  });

  testWidgets('O aparelho sugere os da empresa antes dos da lista geral', (
    tester,
  ) async {
    await abrirNovaOs(
      tester,
      sugestoes: const [
        SugestaoEquipamento(
          nome: 'Câmera Sony A6400',
          usos: 4,
          daEmpresa: true,
        ),
      ],
    );

    await preencherCampo(tester, 'Aparelho, marca e modelo *', 'camera');
    await tester.pumpAndSettle();

    final daEmpresa = tester.getTopLeft(find.text('Câmera Sony A6400'));
    final geral = tester.getTopLeft(find.text('Câmera Canon'));
    expect(daEmpresa.dy, lessThan(geral.dy));
    expect(find.text('4 OS na sua empresa'), findsOneWidget);
  });

  testWidgets('Enter escolhe a sugestão de aparelho', (tester) async {
    await abrirNovaOs(
      tester,
      sugestoes: const [
        SugestaoEquipamento(
          nome: 'Câmera Sony A6400',
          usos: 4,
          daEmpresa: true,
        ),
      ],
    );

    await preencherCampo(tester, 'Aparelho, marca e modelo *', 'camera');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    final campo = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Aparelho, marca e modelo *'),
    );
    expect(campo.controller!.text, 'Câmera Sony A6400');
  });

  testWidgets('Os nomes que começam com o que foi digitado vêm primeiro', (
    tester,
  ) async {
    await abrirNovaOs(
      tester,
      clientes: const [
        ClienteResumo(id: 'c6', nome: 'Carlos Menezes'),
        ClienteResumo(id: 'c7', nome: 'Ana Beatriz Lima'),
      ],
    );

    await preencherCampo(tester, 'Nome completo *', 'a');
    await tester.pumpAndSettle();

    final ana = tester.getTopLeft(find.text('Ana Beatriz Lima'));
    final carlos = tester.getTopLeft(find.text('Carlos Menezes'));
    expect(ana.dy, lessThan(carlos.dy));
  });
}
