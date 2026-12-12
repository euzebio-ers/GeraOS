import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/widgets/codigo_qr.dart';
import 'package:geraos/features/organizacao/data/equipe_repository.dart';
import 'package:geraos/features/organizacao/domain/equipe.dart';
import 'package:geraos/features/organizacao/domain/membro_atual.dart';
import 'package:geraos/features/organizacao/presentation/dialogo_convite.dart';

import '../../helpers/app_teste.dart';

const _admin = MembroAtual(
  id: 'm1',
  nome: 'Euzébio Souza',
  ehAdmin: true,
  organizacaoId: 'o1',
  nomeOrganizacao: 'TecFix Assistência',
);

const _tecnico = MembroAtual(
  id: 'm2',
  nome: 'Rafael Moura',
  ehAdmin: false,
  organizacaoId: 'o1',
  nomeOrganizacao: 'TecFix Assistência',
);

List<MembroEquipe> _equipe() => const [
  MembroEquipe(
    id: 'm1',
    nome: 'Euzébio Souza',
    email: 'euzebio@teste.com',
    ehAdmin: true,
    ativo: true,
    eu: true,
  ),
  MembroEquipe(
    id: 'm2',
    nome: 'Rafael Moura',
    email: 'rafael@teste.com',
    ehAdmin: false,
    ativo: true,
    eu: false,
  ),
  MembroEquipe(
    id: 'm3',
    nome: 'Carla Dias',
    email: 'carla@teste.com',
    ehAdmin: false,
    ativo: false,
    eu: false,
  ),
];

Future<EquipeRepositoryFalso> abrirEquipe(
  WidgetTester tester, {
  List<ConvitePendente> convites = const [],
}) async {
  final repositorio = EquipeRepositoryFalso(
    membros: _equipe(),
    convites: [...convites],
  );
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

void main() {
  test('O link e a mensagem do convite levam à tela de convite', () {
    final convite = ConviteCriado(
      id: 'c1',
      token: 'abc123',
      expiraEm: DateTime(2026, 12, 6, 14, 30),
    );
    final link = convite.link('https://geraos.vercel.app');
    expect(link, 'https://geraos.vercel.app/convite/abc123');

    final mensagem = mensagemConvite(
      nomeEmpresa: 'TecFix Assistência',
      link: link,
      expiraEm: convite.expiraEm,
    );
    expect(mensagem, contains('TecFix Assistência'));
    expect(mensagem, contains(link));
    expect(mensagem, contains('06/12/2026 14:30'));
  });

  testWidgets('Só o administrador vê a Equipe nos Ajustes', (tester) async {
    await montarApp(
      tester,
      EstadoAutenticacaoFalso(logado: true),
      organizacao: EstadoOrganizacaoFalso(membro: _tecnico),
    );
    await tester.tap(find.text('Mais'));
    await tester.pumpAndSettle();

    expect(find.text('Equipe'), findsNothing);
  });

  testWidgets('A equipe mostra cada pessoa com papel e e-mail', (tester) async {
    await abrirEquipe(tester);

    expect(find.text('Euzébio Souza (você)'), findsOneWidget);
    expect(find.text('Técnico · rafael@teste.com'), findsOneWidget);
    expect(find.text('Técnico · carla@teste.com · desativado'), findsOneWidget);

    expect(find.byTooltip('Desativar Rafael Moura'), findsOneWidget);
    expect(find.byTooltip('Desativar Euzébio Souza'), findsNothing);
    expect(find.byTooltip('Desativar Carla Dias'), findsNothing);
  });

  testWidgets('Convidar por link mostra o QR code e o link', (tester) async {
    final repositorio = await abrirEquipe(tester);

    await tester.tap(find.text('Convidar por link'));
    await tester.pumpAndSettle();

    expect(repositorio.convitesCriados, 1);
    expect(find.text('Convite criado'), findsOneWidget);
    expect(find.byType(CodigoQr), findsOneWidget);
    expect(
      find.text('https://geraos.vercel.app/convite/codigo1'),
      findsOneWidget,
    );

    await tester.tap(find.text('Pronto'));
    await tester.pumpAndSettle();
    expect(find.byType(CodigoQr), findsNothing);
  });

  testWidgets('Cancelar um convite pendente pede confirmação', (tester) async {
    final agora = DateTime.now();
    final repositorio = await abrirEquipe(
      tester,
      convites: [
        ConvitePendente(
          id: 'c1',
          criadoEm: agora,
          expiraEm: agora.add(const Duration(hours: 48)),
        ),
      ],
    );

    expect(find.text('Convites pendentes'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar convite'));
    await tester.pumpAndSettle();

    expect(repositorio.conviteCancelado, 'c1');
    expect(find.text('Convite cancelado.'), findsOneWidget);
    expect(find.text('Convites pendentes'), findsNothing);
  });

  testWidgets('Desativar um técnico pede confirmação', (tester) async {
    final repositorio = await abrirEquipe(tester);

    await tester.tap(find.byTooltip('Desativar Rafael Moura'));
    await tester.pumpAndSettle();

    expect(find.text('Desativar Rafael Moura?'), findsOneWidget);

    await tester.tap(find.text('Desativar'));
    await tester.pumpAndSettle();

    expect(repositorio.membroDesativado, 'm2');
    expect(find.text('Rafael Moura foi desativado.'), findsOneWidget);
  });

  testWidgets('O erro do banco aparece na tela', (tester) async {
    final repositorio = await abrirEquipe(tester);
    repositorio.falha = const FalhaEquipe(
      'Limite de 10 convites pendentes. Cancele algum antes de criar outro.',
    );

    await tester.tap(find.text('Convidar por link'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Limite de 10 convites pendentes. Cancele algum antes de criar outro.',
      ),
      findsOneWidget,
    );
    expect(find.byType(CodigoQr), findsNothing);
  });
}
