import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/clientes/domain/cliente_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/os_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';

import '../../helpers/app_teste.dart';

const _clientes = [
  ClienteResumo(id: '1', nome: 'Carlos Menezes', telefone: '+5571991205567'),
  ClienteResumo(id: '2', nome: 'Marina Costa', telefone: '+5571992341180'),
];

final _ordens = [
  OsResumo(
    id: 'os-1',
    numero: 127,
    status: StatusOs.emAndamento,
    equipamento: 'iPhone 12',
    clienteId: '2',
    clienteNome: 'Marina Costa',
    criadoEm: DateTime(2026, 11, 5, 14),
  ),
  OsResumo(
    id: 'os-3',
    numero: 126,
    status: StatusOs.aberta,
    equipamento: 'Smart TV LG',
    clienteId: '1',
    clienteNome: 'Carlos Menezes',
    criadoEm: DateTime(2026, 11, 4),
  ),
];

void main() {
  testWidgets('No computador, a OS aberta pela ficha fica ao lado da lista', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      clientesRepository: ClientesRepositoryFalso(clientes: _clientes),
      ordensServicoRepository: OrdensServicoRepositoryFalso(ordens: _ordens),
    );
    await tester.tap(find.text('Clientes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marina Costa'));
    await tester.pumpAndSettle();

    expect(find.text('Smart TV LG'), findsNothing);

    await tester.tap(find.text('iPhone 12'));
    await tester.pumpAndSettle();

    expect(find.text('Histórico de OS'), findsNothing);
    expect(find.text('Smart TV LG'), findsOneWidget);
  });
}
