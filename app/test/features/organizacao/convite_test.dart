import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:geraos/core/router/rotas.dart';
import 'package:geraos/features/organizacao/data/equipe_repository.dart';
import 'package:geraos/features/organizacao/data/estado_organizacao.dart';
import 'package:geraos/features/organizacao/domain/equipe.dart';
import 'package:geraos/features/organizacao/domain/membro_atual.dart';

import '../../helpers/app_teste.dart';

final _convite = ConviteRecebido(
  nomeEmpresa: 'TecFix Assistência',
  expiraEm: DateTime(2026, 12, 11, 15, 0),
);

/// Abre o link do convite, como se a pessoa tivesse lido o QR code.
Future<void> abrirConvite(WidgetTester tester) async {
  final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
  router.go(Rotas.convite('codigo1'));
  await tester.pumpAndSettle();
}

void main() {
  test('Só endereços de convite são reconhecidos', () {
    expect(Rotas.ehConvite('/convite/abc123'), isTrue);
    expect(Rotas.ehConvite('/convite/'), isFalse);
    expect(Rotas.ehConvite('/convite/abc/../os'), isFalse);
    expect(Rotas.ehConvite('/os/abc123'), isFalse);
    expect(Rotas.ehConvite(null), isFalse);
  });

  testWidgets('Sem login, o convite mostra a empresa e os caminhos', (
    tester,
  ) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: false),
      equipeRepository: EquipeRepositoryFalso()..conviteRecebido = _convite,
    );
    await abrirConvite(tester);

    expect(find.text('Você foi convidado'), findsOneWidget);
    expect(
      find.text('Para a equipe da TecFix Assistência no GeraOS.'),
      findsOneWidget,
    );
    expect(find.text('Criar minha conta'), findsOneWidget);
    expect(find.text('Já tenho conta'), findsOneWidget);
  });

  testWidgets('A conta criada pelo convite não pede a empresa', (tester) async {
    final auth = AuthRepositoryFalso();
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: false),
      authRepository: auth,
      equipeRepository: EquipeRepositoryFalso()..conviteRecebido = _convite,
    );
    await abrirConvite(tester);

    await tester.tap(find.text('Criar minha conta'));
    await tester.pumpAndSettle();

    expect(find.text('Nome da empresa'), findsNothing);
    expect(find.textContaining('pelo convite'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Seu nome'),
      'Rafael Moura',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-mail'),
      'rafael@teste.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Senha'),
      'senha1234',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirme a senha'),
      'senha1234',
    );
    final botao = find.widgetWithText(FilledButton, 'Criar conta');
    await tester.ensureVisible(botao);
    await tester.tap(botao);
    await tester.pumpAndSettle();

    expect(auth.nomeCadastrado, 'Rafael Moura');
    expect(auth.organizacaoCadastrada, '');
    expect(auth.caminhoDeVoltaCadastrado, '/convite/codigo1');
  });

  testWidgets('Depois de entrar na conta, a pessoa volta para o convite', (
    tester,
  ) async {
    final auth = EstadoAutenticacaoFalso(logado: false);
    await montarApp(
      tester,
      auth,
      organizacao: EstadoOrganizacaoFalso(
        situacao: SituacaoOrganizacao.semOrganizacao,
      ),
      equipeRepository: EquipeRepositoryFalso()..conviteRecebido = _convite,
    );
    await abrirConvite(tester);

    await tester.tap(find.text('Já tenho conta'));
    await tester.pumpAndSettle();
    expect(find.text('Criar minha conta'), findsOneWidget);

    auth.alterarLogin(true);
    await tester.pumpAndSettle();

    expect(find.text('Entrar na equipe'), findsOneWidget);
    expect(find.text('Sua empresa'), findsNothing);
  });

  testWidgets('Sem empresa, a pessoa confirma o nome e entra na equipe', (
    tester,
  ) async {
    final organizacao = EstadoOrganizacaoFalso(
      situacao: SituacaoOrganizacao.semOrganizacao,
    );
    final equipe = EquipeRepositoryFalso()..conviteRecebido = _convite;
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: organizacao,
      organizacaoRepository: OrganizacaoRepositoryFalso(nome: 'Rafael Moura'),
      equipeRepository: equipe,
    );
    await abrirConvite(tester);

    expect(find.text('Rafael Moura'), findsOneWidget);

    await tester.tap(find.text('Entrar na equipe'));
    await tester.pumpAndSettle();

    expect(equipe.conviteAceito, 'codigo1');
    expect(equipe.nomeAoAceitar, 'Rafael Moura');
    expect(organizacao.atualizacoes, 1);
    expect(find.text('Hoje na bancada'), findsOneWidget);
  });

  testWidgets('O erro ao aceitar aparece na tela', (tester) async {
    final equipe = EquipeRepositoryFalso()
      ..conviteRecebido = _convite
      ..falha = const FalhaEquipe(
        'Este convite expirou. Peça um novo ao administrador.',
      );
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: EstadoOrganizacaoFalso(
        situacao: SituacaoOrganizacao.semOrganizacao,
      ),
      organizacaoRepository: OrganizacaoRepositoryFalso(nome: 'Rafael Moura'),
      equipeRepository: equipe,
    );
    await abrirConvite(tester);

    await tester.tap(find.text('Entrar na equipe'));
    await tester.pumpAndSettle();

    expect(
      find.text('Este convite expirou. Peça um novo ao administrador.'),
      findsOneWidget,
    );
    expect(find.text('Entrar na equipe'), findsOneWidget);
  });

  testWidgets('Quem já tem empresa é avisado', (tester) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: EstadoOrganizacaoFalso(
        membro: const MembroAtual(
          id: 'm9',
          nome: 'Ana Souza',
          ehAdmin: true,
          organizacaoId: 'o9',
          nomeOrganizacao: 'Outra Assistência',
        ),
      ),
      equipeRepository: EquipeRepositoryFalso()..conviteRecebido = _convite,
    );
    await abrirConvite(tester);

    expect(find.text('Esta conta já é da Outra Assistência.'), findsOneWidget);
    expect(find.text('Voltar para a Outra Assistência'), findsOneWidget);
    expect(find.text('Entrar na equipe'), findsNothing);
  });

  testWidgets('Convite usado, cancelado ou vencido avisa', (tester) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: false),
      equipeRepository: EquipeRepositoryFalso(),
    );
    await abrirConvite(tester);

    expect(find.text('Este convite não vale mais'), findsOneWidget);
    expect(find.text('Ir para o login'), findsOneWidget);
  });
}
