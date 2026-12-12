import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/datas.dart';
import '../../../core/router/rotas.dart';
import '../../../core/validation/validadores.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/data/estado_autenticacao.dart';
import '../data/equipe_repository.dart';
import '../data/estado_organizacao.dart';
import '../data/organizacao_repository.dart';
import '../domain/equipe.dart';
import '../domain/membro_atual.dart';

/// A tela que abre pelo link (ou QR code) do convite. Funciona com e sem
/// login: quem não tem conta cria uma, quem tem entra, e no fim a pessoa
/// confirma o nome e passa a fazer parte da empresa como técnico.
class ConvitePage extends ConsumerWidget {
  const ConvitePage({super.key, required this.token});

  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final convite = ref.watch(conviteRecebidoProvider(token));

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: convite.when(
                data: (dados) => dados == null
                    ? const _ConviteInvalido()
                    : _Convite(token: token, convite: dados),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (erro, pilha) => _ErroAoCarregar(
                  aoTentar: () =>
                      ref.invalidate(conviteRecebidoProvider(token)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Convite extends ConsumerStatefulWidget {
  const _Convite({required this.token, required this.convite});

  final String token;
  final ConviteRecebido convite;

  @override
  ConsumerState<_Convite> createState() => _ConviteState();
}

class _ConviteState extends ConsumerState<_Convite> {
  final _formKey = GlobalKey<FormState>();
  final _nome = TextEditingController();

  bool _entrando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _nome.text =
        ref.read(organizacaoRepositoryProvider).dadosDoCadastro().nome ?? '';
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  /// Uma tela de entrada que, depois do login, volta para este convite.
  String _comConvite(String rota) => Uri(
    path: rota,
    queryParameters: {'de': Rotas.convite(widget.token)},
  ).toString();

  Future<void> _aceitar() async {
    if (!_formKey.currentState!.validate()) return;
    final router = GoRouter.of(context);

    setState(() {
      _entrando = true;
      _erro = null;
    });

    try {
      await ref
          .read(equipeRepositoryProvider)
          .aceitarConvite(widget.token, nome: _nome.text);
      await ref.read(estadoOrganizacaoProvider).atualizarMembro();
      router.go(Rotas.paginaInicial);
    } on FalhaEquipe catch (falha) {
      if (mounted) {
        setState(() {
          _erro = falha.mensagem;
          _entrando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(estadoAutenticacaoProvider);
    final membro = ref.watch(membroAtualProvider);

    // Redesenha ao entrar ou sair da conta sem trocar de tela.
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) =>
          _conteudo(context, logado: auth.logado, membro: membro),
    );
  }

  Widget _conteudo(
    BuildContext context, {
    required bool logado,
    required MembroAtual? membro,
  }) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.groups_outlined, size: 64, color: tema.colorScheme.primary),
        const SizedBox(height: 16),
        Text(
          'Você foi convidado',
          style: tema.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Para a equipe da ${widget.convite.nomeEmpresa} no GeraOS.',
          style: tema.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Convite válido até ${dataHoraCompleta(widget.convite.expiraEm)}.',
          style: tema.textTheme.bodySmall?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        if (!logado) ...[
          FilledButton(
            onPressed: () => context.go(_comConvite(Rotas.cadastro)),
            child: const Text('Criar minha conta'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => context.go(_comConvite(Rotas.login)),
            child: const Text('Já tenho conta'),
          ),
        ] else if (membro != null) ...[
          Text(
            'Esta conta já é da ${membro.nomeOrganizacao}.',
            style: tema.textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Cada conta participa de uma empresa só. Para entrar na equipe '
            'da ${widget.convite.nomeEmpresa}, saia e crie uma conta com '
            'outro e-mail.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => ref.read(authRepositoryProvider).sair(),
            child: const Text('Sair e criar outra conta'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => context.go(Rotas.paginaInicial),
            child: Text('Voltar para a ${membro.nomeOrganizacao}'),
          ),
        ] else
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nome,
                  decoration: const InputDecoration(
                    labelText: 'Seu nome',
                    helperText: 'É assim que a equipe vai ver você.',
                  ),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  validator: Validadores.nome,
                  enabled: !_entrando,
                  onFieldSubmitted: (_) => _aceitar(),
                ),
                if (_erro != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _erro!,
                    style: TextStyle(color: tema.colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _entrando ? null : _aceitar,
                  child: _entrando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Entrar na equipe'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _entrando
                      ? null
                      : () => ref.read(authRepositoryProvider).sair(),
                  child: const Text('Sair desta conta'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ConviteInvalido extends ConsumerWidget {
  const _ConviteInvalido();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final logado = ref.read(estadoAutenticacaoProvider).logado;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.link_off_rounded, size: 64, color: tema.colorScheme.error),
        const SizedBox(height: 16),
        Text(
          'Este convite não vale mais',
          style: tema.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Ele pode já ter sido usado, cancelado ou passado do prazo de '
          '48 horas. Peça um novo ao administrador da empresa.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () =>
              context.go(logado ? Rotas.paginaInicial : Rotas.login),
          child: Text(logado ? 'Continuar' : 'Ir para o login'),
        ),
      ],
    );
  }
}

class _ErroAoCarregar extends StatelessWidget {
  const _ErroAoCarregar({required this.aoTentar});

  final VoidCallback aoTentar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Não foi possível abrir o convite. Verifique sua conexão.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: aoTentar,
          child: const Text('Tentar de novo'),
        ),
      ],
    );
  }
}
