import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/organizacao/domain/membro_atual.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/app_teste.dart';

const _tecnico = MembroAtual(
  id: 'm1',
  nome: 'Rafael Moura',
  ehAdmin: false,
  organizacaoId: 'o1',
  nomeOrganizacao: 'TecFix Assistência',
);

const _admin = MembroAtual(
  id: 'm2',
  nome: 'Euzébio Souza',
  ehAdmin: true,
  organizacaoId: 'o1',
  nomeOrganizacao: 'TecFix Assistência',
);

/// Repositório falso que, ao sair, também encerra a sessão.
class _AuthQueEncerraSessao extends AuthRepositoryFalso {
  _AuthQueEncerraSessao(this.auth);

  final EstadoAutenticacaoFalso auth;

  @override
  Future<void> sair() async {
    await super.sair();
    auth.alterarLogin(false);
  }
}

Future<void> abrirMenu(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('menu-conta')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Tocar no avatar mostra o nome e o papel do técnico', (
    tester,
  ) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: EstadoOrganizacaoFalso(membro: _tecnico),
    );

    await abrirMenu(tester);

    expect(find.text('Rafael Moura'), findsOneWidget);
    expect(find.text('Técnico'), findsOneWidget);
    expect(find.byKey(const Key('menu-ajustes')), findsOneWidget);
    expect(find.byKey(const Key('menu-sair')), findsOneWidget);
  });

  testWidgets('Para o administrador o menu mostra o papel dele', (
    tester,
  ) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: EstadoOrganizacaoFalso(membro: _admin),
    );

    await abrirMenu(tester);

    expect(find.text('Administrador'), findsOneWidget);
  });

  testWidgets('Ajustes no menu abre a tela de Ajustes', (tester) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: EstadoOrganizacaoFalso(membro: _tecnico),
    );

    await abrirMenu(tester);
    await tester.tap(find.byKey(const Key('menu-ajustes')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Ajustes'), findsOneWidget);
  });

  testWidgets('Sair da conta no menu leva ao login', (tester) async {
    final auth = EstadoAutenticacaoFalso(logado: true);
    await montarApp(
      tester,
      auth,
      authRepository: _AuthQueEncerraSessao(auth),
      organizacao: EstadoOrganizacaoFalso(membro: _tecnico),
    );

    await abrirMenu(tester);
    await tester.tap(find.byKey(const Key('menu-sair')));
    await tester.pumpAndSettle();

    expect(find.text('Entrar'), findsOneWidget);
    final router = GoRouter.of(tester.element(find.text('Entrar')));
    expect(router.routerDelegate.currentConfiguration.uri.toString(), '/login');
  });
}
