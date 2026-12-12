import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/ambiente.dart';
import '../../../core/router/rotas.dart';
import '../../../core/validation/validadores.dart';
import '../data/equipe_repository.dart';

/// Abre a janela para o administrador cadastrar um técnico pelo e-mail.
/// Devolve o e-mail cadastrado, ou `null` se a pessoa desistir.
Future<String?> cadastrarTecnico(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (context) => const _DialogoCadastrarTecnico(),
  );
}

class _DialogoCadastrarTecnico extends ConsumerStatefulWidget {
  const _DialogoCadastrarTecnico();

  @override
  ConsumerState<_DialogoCadastrarTecnico> createState() =>
      _DialogoCadastrarTecnicoState();
}

class _DialogoCadastrarTecnicoState
    extends ConsumerState<_DialogoCadastrarTecnico> {
  final _formKey = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _email = TextEditingController();

  bool _enviando = false;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _cadastrar() async {
    if (!_formKey.currentState!.validate()) return;
    final navegador = Navigator.of(context);
    final email = _email.text.trim();

    setState(() {
      _enviando = true;
      _erro = null;
    });

    try {
      await ref
          .read(equipeRepositoryProvider)
          .cadastrarTecnico(
            nome: _nome.text.trim(),
            email: email,
            // A tela onde o técnico cria a senha, neste mesmo site.
            destino: '${Ambiente.origemDosLinks}${Rotas.novaSenha}',
          );
      navegador.pop(email);
    } on FalhaEquipe catch (falha) {
      if (mounted) {
        setState(() {
          _erro = falha.mensagem;
          _enviando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return AlertDialog(
      title: const Text('Cadastrar técnico'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'O técnico recebe um e-mail para criar a senha e já entra '
                'na sua empresa.',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nome,
                decoration: const InputDecoration(labelText: 'Nome'),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: Validadores.nome,
                enabled: !_enviando,
                autofocus: true,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                decoration: const InputDecoration(labelText: 'E-mail'),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                validator: Validadores.email,
                enabled: !_enviando,
                onFieldSubmitted: (_) => _cadastrar(),
              ),
              if (_erro != null) ...[
                const SizedBox(height: 16),
                Text(_erro!, style: TextStyle(color: tema.colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _enviando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _enviando ? null : _cadastrar,
          style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
          child: _enviando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Cadastrar'),
        ),
      ],
    );
  }
}
