import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/rotas.dart';
import '../../../core/widgets/avatar_iniciais.dart';
import '../../auth/data/auth_repository.dart';
import '../../organizacao/domain/membro_atual.dart';

enum _AcaoConta { ajustes, sair }

/// O avatar da Início. Ao tocar, mostra quem está logado e deixa
/// ir para Ajustes ou sair da conta.
class MenuConta extends ConsumerWidget {
  const MenuConta({super.key, required this.membro});

  final MembroAtual membro;

  Future<void> _escolher(
    BuildContext context,
    WidgetRef ref,
    _AcaoConta acao,
  ) async {
    final router = GoRouter.of(context);
    switch (acao) {
      case _AcaoConta.ajustes:
        router.go(Rotas.mais);
      case _AcaoConta.sair:
        // Igual à tela de Ajustes: sair leva ao login "limpo".
        await ref.read(authRepositoryProvider).sair();
        router.go(Rotas.login);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);

    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<_AcaoConta>(
        key: const Key('menu-conta'),
        tooltip: 'Conta',
        position: PopupMenuPosition.under,
        onSelected: (acao) => _escolher(context, ref, acao),
        itemBuilder: (context) => [
          PopupMenuItem<_AcaoConta>(
            enabled: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  membro.nome,
                  style: tema.textTheme.titleSmall?.copyWith(
                    color: tema.colorScheme.onSurface,
                  ),
                ),
                Text(
                  membro.ehAdmin ? 'Administrador' : 'Técnico',
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(),
          const PopupMenuItem<_AcaoConta>(
            key: Key('menu-ajustes'),
            value: _AcaoConta.ajustes,
            child: Row(
              children: [
                Icon(Icons.settings_outlined),
                SizedBox(width: 12),
                Text('Ajustes'),
              ],
            ),
          ),
          const PopupMenuItem<_AcaoConta>(
            key: Key('menu-sair'),
            value: _AcaoConta.sair,
            child: Row(
              children: [
                Icon(Icons.logout_rounded),
                SizedBox(width: 12),
                Text('Sair da conta'),
              ],
            ),
          ),
        ],
        child: AvatarIniciais(nome: membro.nome),
      ),
    );
  }
}
