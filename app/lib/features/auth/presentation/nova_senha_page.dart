import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/rotas.dart';
import '../../../core/validation/validadores.dart';
import '../data/auth_repository.dart';
import '../data/estado_autenticacao.dart';
import '../domain/falha_autenticacao.dart';

/// Tela de criar a senha. Serve para dois casos:
/// - quem tocou em "Esqueci minha senha" e veio pelo link do e-mail;
/// - o técnico cadastrado pelo administrador, no primeiro acesso.
class NovaSenhaPage extends ConsumerStatefulWidget {
  const NovaSenhaPage({super.key});

  @override
  ConsumerState<NovaSenhaPage> createState() => _NovaSenhaPageState();
}

class _NovaSenhaPageState extends ConsumerState<NovaSenhaPage> {
  final _formKey = GlobalKey<FormState>();
  final _senha = TextEditingController();
  final _confirmacao = TextEditingController();

  bool _carregando = false;
  bool _senhaVisivel = false;
  String? _erro;

  @override
  void dispose() {
    _senha.dispose();
    _confirmacao.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;

    final auth = ref.read(estadoAutenticacaoProvider);
    // Lido antes de salvar: depois disso a marca de primeiro acesso some.
    final primeiroAcesso = auth.primeiroAcesso;
    final mensagens = ScaffoldMessenger.of(context);

    setState(() {
      _carregando = true;
      _erro = null;
    });

    try {
      await ref.read(authRepositoryProvider).definirNovaSenha(_senha.text);
      auth.concluirRecuperacao();
      mensagens.showSnackBar(
        SnackBar(
          content: Text(
            primeiroAcesso
                ? 'Senha criada. Bem-vindo à equipe!'
                : 'Senha alterada com sucesso.',
          ),
        ),
      );
      if (mounted) context.go(Rotas.paginaInicial);
    } on FalhaAutenticacao catch (falha) {
      if (mounted) setState(() => _erro = falha.mensagem);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final primeiroAcesso = ref.watch(estadoAutenticacaoProvider).primeiroAcesso;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        primeiroAcesso ? 'Crie sua senha' : 'Nova senha',
                        style: tema.textTheme.headlineMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        primeiroAcesso
                            ? 'Bem-vindo à equipe! Crie uma senha para entrar '
                                  'no GeraOS.'
                            : 'Escolha uma nova senha para a sua conta.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _senha,
                        decoration: InputDecoration(
                          labelText: 'Nova senha',
                          helperText:
                              'Mínimo de 8 caracteres, com letras e números.',
                          suffixIcon: IconButton(
                            tooltip: _senhaVisivel
                                ? 'Ocultar senha'
                                : 'Mostrar senha',
                            icon: Icon(
                              _senhaVisivel
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () =>
                                setState(() => _senhaVisivel = !_senhaVisivel),
                          ),
                        ),
                        obscureText: !_senhaVisivel,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        validator: Validadores.senhaCadastro,
                        enabled: !_carregando,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _confirmacao,
                        decoration: const InputDecoration(
                          labelText: 'Confirme a nova senha',
                        ),
                        obscureText: !_senhaVisivel,
                        textInputAction: TextInputAction.done,
                        validator: Validadores.confirmacaoSenha(
                          () => _senha.text,
                        ),
                        enabled: !_carregando,
                        onFieldSubmitted: (_) => _salvar(),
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
                        onPressed: _carregando ? null : _salvar,
                        child: _carregando
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                primeiroAcesso
                                    ? 'Criar senha e entrar'
                                    : 'Salvar nova senha',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
