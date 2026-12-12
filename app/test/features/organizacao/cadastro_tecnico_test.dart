import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/organizacao/data/equipe_repository.dart';
import 'package:geraos/features/organizacao/domain/equipe.dart';
import 'package:geraos/features/organizacao/domain/membro_atual.dart';

import '../../helpers/app_teste.dart';

const _admin = MembroAtual(
  id: 'm1',
  nome: 'Euzébio Souza',
  ehAdmin: true,
  organizacaoId: 'o1',
  nomeOrganizacao: 'TecFix Assistência',
);

/// Abre Ajustes › Equipe logado como administrador.
Future<EquipeRepositoryFalso> _abrirEquipe(
  WidgetTester tester, {
  List<MembroEquipe> membros = const [],
}) async {
  final repositorio = EquipeRepositoryFalso(membros: [...membros]);
  await montarApp(
    tester,
    EstadoAutenticacaoFalso(logado: true),
    organizacao: EstadoOrganizacaoFalso(membro: _admin),
    equipeRepository: repositorio,
  );
  await tester.tap(find.text('Mais'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Equipe'));
  await tester.pumpAndSettle();
  return repositorio;
}

/// Preenche a janela "Cadastrar técnico" e confirma.
Future<void> _cadastrar(WidgetTester tester) async {
  await tester.tap(find.text('Cadastrar técnico'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Nome'),
    'Carla Mendes',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'E-mail'),
    'carla@teste.com',
  );
  await tester.tap(find.widgetWithText(FilledButton, 'Cadastrar'));
  await tester.pumpAndSettle();
}

void main() {
  test('A lista da equipe lê quem está aguardando o primeiro acesso', () {
    final membro = MembroEquipe.deJson({
      'id': 'm4',
      'nome': 'Carla Mendes',
      'email': 'carla@teste.com',
      'papel': 'tecnico',
      'ativo': true,
      'eu': false,
      'aguardando_primeiro_acesso': true,
    });

    expect(membro.aguardandoPrimeiroAcesso, isTrue);
  });

  testWidgets('O admin cadastra o técnico pelo e-mail', (tester) async {
    final repositorio = await _abrirEquipe(tester);

    await _cadastrar(tester);

    final cadastro = repositorio.tecnicoCadastrado!;
    expect(cadastro.nome, 'Carla Mendes');
    expect(cadastro.email, 'carla@teste.com');
    expect(cadastro.destino, endsWith('/nova-senha'));
    expect(find.text('Convite enviado para carla@teste.com.'), findsOneWidget);
  });

  testWidgets('O erro do cadastro aparece na janela', (tester) async {
    final repositorio = await _abrirEquipe(tester);
    repositorio.falha = const FalhaEquipe(
      'Este e-mail já tem conta no GeraOS. Use o convite por link.',
    );

    await _cadastrar(tester);

    expect(
      find.text('Este e-mail já tem conta no GeraOS. Use o convite por link.'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('Quem ainda não entrou aparece como aguardando', (tester) async {
    await _abrirEquipe(
      tester,
      membros: const [
        MembroEquipe(
          id: 'm4',
          nome: 'Carla Mendes',
          email: 'carla@teste.com',
          ehAdmin: false,
          ativo: true,
          eu: false,
          aguardandoPrimeiroAcesso: true,
        ),
      ],
    );

    expect(find.textContaining('aguardando o primeiro acesso'), findsOneWidget);
  });

  testWidgets('No primeiro acesso o técnico cria a senha e entra', (
    tester,
  ) async {
    final auth = EstadoAutenticacaoFalso(
      logado: true,
      recuperandoSenha: true,
      primeiroAcesso: true,
    );
    final repositorio = AuthRepositoryFalso();
    await montarApp(tester, auth, authRepository: repositorio);

    expect(find.text('Crie sua senha'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nova senha'),
      'senhaNova123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirme a nova senha'),
      'senhaNova123',
    );
    await tester.tap(find.text('Criar senha e entrar'));
    await tester.pumpAndSettle();

    expect(repositorio.novaSenhaDefinida, 'senhaNova123');
    expect(auth.primeiroAcesso, isFalse);
  });
}
