import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:geraos/core/router/rotas.dart';
import 'package:geraos/features/organizacao/data/estado_organizacao.dart';
import 'package:geraos/features/organizacao/domain/equipe.dart';

import '../../helpers/app_teste.dart';

EstadoOrganizacaoFalso _removido() =>
    EstadoOrganizacaoFalso(situacao: SituacaoOrganizacao.acessoRemovido)
      ..empresaRemovida = 'TecFix Assistência';

void main() {
  testWidgets('Quem foi desativado vê o aviso, e não a criação de empresa', (
    tester,
  ) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: _removido(),
    );

    expect(find.text('Seu acesso foi removido'), findsOneWidget);
    expect(find.textContaining('TecFix Assistência'), findsOneWidget);
    expect(find.text('Sua empresa'), findsNothing);
  });

  testWidgets('Dá para sair da conta pelo aviso', (tester) async {
    final auth = AuthRepositoryFalso();
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      authRepository: auth,
      organizacao: _removido(),
    );

    await tester.tap(find.text('Sair da conta'));
    await tester.pumpAndSettle();

    expect(auth.saidas, 1);
  });

  testWidgets('Verificar de novo volta ao app se o acesso voltou', (
    tester,
  ) async {
    final organizacao = _removido();
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: organizacao,
    );

    await tester.tap(find.text('Verificar de novo'));
    await tester.pumpAndSettle();

    expect(organizacao.recarregamentos, 1);
    expect(find.text('Hoje na bancada'), findsOneWidget);
  });

  testWidgets('Um convite novo continua abrindo', (tester) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: _removido(),
      equipeRepository: EquipeRepositoryFalso()
        ..conviteRecebido = ConviteRecebido(
          nomeEmpresa: 'TecFix Assistência',
          expiraEm: DateTime(2026, 12, 11, 15, 0),
        ),
    );

    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.go(Rotas.convite('codigo1'));
    await tester.pumpAndSettle();

    expect(find.text('Entrar na equipe'), findsOneWidget);
  });
}
