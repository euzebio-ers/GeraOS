import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:geraos/core/router/rotas.dart';
import 'package:geraos/features/organizacao/domain/equipe.dart';
import 'package:geraos/features/organizacao/domain/membro_atual.dart';

import '../../helpers/app_teste.dart';

void main() {
  testWidgets('Quem já tem empresa pode sair para criar outra conta', (
    tester,
  ) async {
    final auth = AuthRepositoryFalso();
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      authRepository: auth,
      organizacao: EstadoOrganizacaoFalso(
        membro: const MembroAtual(
          id: 'm9',
          nome: 'Ana Souza',
          ehAdmin: true,
          organizacaoId: 'o9',
          nomeOrganizacao: 'Outra Assistência',
        ),
      ),
      equipeRepository: EquipeRepositoryFalso()
        ..conviteRecebido = ConviteRecebido(
          nomeEmpresa: 'TecFix Assistência',
          expiraEm: DateTime(2026, 12, 14, 15, 0),
        ),
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(Rotas.convite('codigo1'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Para entrar na equipe da TecFix Assistência'),
      findsOneWidget,
    );

    await tester.tap(find.text('Sair e criar outra conta'));
    await tester.pumpAndSettle();

    expect(auth.saidas, 1);
  });
}
