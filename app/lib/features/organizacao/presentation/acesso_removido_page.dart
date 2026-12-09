import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_repository.dart';
import '../data/estado_organizacao.dart';

/// Para quem foi desativado pelo administrador: explica o que aconteceu,
/// em vez de oferecer a criação de uma empresa nova.
class AcessoRemovidoPage extends ConsumerWidget {
  const AcessoRemovidoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final estado = ref.watch(estadoOrganizacaoProvider);
    final empresa = estado.empresaRemovida;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.person_off_outlined,
                    size: 64,
                    color: tema.colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Seu acesso foi removido',
                    style: tema.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    empresa == null
                        ? 'O administrador da empresa desativou sua conta '
                              'na equipe.'
                        : 'O administrador da $empresa desativou sua conta '
                              'na equipe.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Se foi engano, peça um novo convite a ele. As OS que '
                    'você registrou continuam salvas na empresa.',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: estado.recarregar,
                    child: const Text('Verificar de novo'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => ref.read(authRepositoryProvider).sair(),
                    child: const Text('Sair da conta'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
