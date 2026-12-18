import 'package:flutter/material.dart';

import '../../domain/status_os.dart';

/// Mostra os próximos status permitidos e devolve o escolhido,
/// ou `null` se a pessoa fechar sem escolher.
Future<StatusOs?> escolherStatus(
  BuildContext context, {
  required StatusOs atual,
  required bool podeReabrir,
  bool pedeMotivoAoIniciar = false,
}) {
  return showModalBottomSheet<StatusOs>(
    context: context,
    showDragHandle: true,
    // Deixa a folha crescer até caber todas as opções com as explicações.
    isScrollControlled: true,
    builder: (context) {
      final tema = Theme.of(context);

      // Rola quando as opções não cabem (OS aberta tem quatro caminhos).
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text('Mudar status', style: tema.textTheme.titleLarge),
              ),
              for (final status in atual.proximos)
                ListTile(
                  leading: Icon(
                    status == StatusOs.cancelada
                        ? Icons.cancel_outlined
                        : Icons.arrow_forward_rounded,
                  ),
                  title: Text(status.rotuloDetalhado),
                  subtitle: switch (status) {
                    StatusOs.cancelada => const Text(
                      'Exige o motivo do cancelamento',
                    ),
                    StatusOs.emAndamento when pedeMotivoAoIniciar => const Text(
                      'Sem aprovação pelo link: pede como o cliente aprovou',
                    ),
                    _ => null,
                  },
                  onTap: () => Navigator.of(context).pop(status),
                ),
              if (atual == StatusOs.entregue && podeReabrir)
                ListTile(
                  leading: const Icon(Icons.replay_rounded),
                  title: const Text('Reabrir (retorno em garantia)'),
                  subtitle: const Text(
                    'Volta para Em análise. Exige o motivo.',
                  ),
                  onTap: () => Navigator.of(context).pop(StatusOs.emAnalise),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}
