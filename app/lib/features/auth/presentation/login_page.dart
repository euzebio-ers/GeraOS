import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/rotas.dart';
import '../../../core/validation/validadores.dart';
import '../../../core/widgets/logo_geraos.dart';
import '../data/auth_repository.dart';
import '../domain/falha_autenticacao.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, this.destino});

  /// Para onde ir depois de entrar (o parâmetro "de" do endereço).
  final String? destino;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _senha = TextEditingController();

  bool _carregando = false;
  bool _senhaVisivel = false;
  String? _erro;

  /// O cadastro, levando junto o convite (ou outro destino), se houver.
  String get _cadastro => widget.destino == null
      ? Rotas.cadastro
      : Uri(
          path: Rotas.cadastro,
          queryParameters: {'de': widget.destino},
        ).toString();

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _carregando = true;
      _erro = null;
    });

    try {
      await ref
          .read(authRepositoryProvider)
          .entrar(email: _email.text, senha: _senha.text);
    } on FalhaAutenticacao catch (falha) {
      if (mounted) setState(() => _erro = falha.mensagem);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
                      const Center(
                        child: LogoGeraOS(tamanho: 72, animado: true),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'GeraOS',
                        style: tema.textTheme.headlineMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      TextFormField(
                        controller: _email,
                        decoration: const InputDecoration(labelText: 'E-mail'),
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        validator: Validadores.email,
                        enabled: !_carregando,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _senha,
                        decoration: InputDecoration(
                          labelText: 'Senha',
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
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        validator: Validadores.senhaLogin,
                        enabled: !_carregando,
                        onFieldSubmitted: (_) => _entrar(),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _carregando
                              ? null
                              : () => context.go(Rotas.recuperarSenha),
                          child: const Text('Esqueci minha senha'),
                        ),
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
                        onPressed: _carregando ? null : _entrar,
                        child: _carregando
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Entrar'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _carregando
                            ? null
                            : () => context.go(_cadastro),
                        child: Text(
                          Rotas.ehConvite(widget.destino)
                              ? 'Criar minha conta'
                              : 'Criar conta da minha empresa',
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
