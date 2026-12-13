import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/rotas.dart';
import '../data/avisos_repository.dart';
import '../domain/aviso.dart';

/// O sino do Início: mostra quantos avisos novos há e abre a tela de
/// avisos. Confere de novo a cada minuto e quando a pessoa volta para o app.
class SinoAvisos extends ConsumerStatefulWidget {
  const SinoAvisos({super.key});

  @override
  ConsumerState<SinoAvisos> createState() => _SinoAvisosState();
}

class _SinoAvisosState extends ConsumerState<SinoAvisos> {
  Timer? _relogio;
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _relogio = Timer.periodic(
      const Duration(minutes: 1),
      (_) => ref.invalidate(avisosProvider),
    );
    _ciclo = AppLifecycleListener(
      onResume: () => ref.invalidate(avisosProvider),
    );
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final avisos = ref.watch(avisosProvider).value ?? const <Aviso>[];
    final novos = avisos.where((aviso) => aviso.novo).length;

    return IconButton(
      key: const Key('sino-avisos'),
      tooltip: novos == 0 ? 'Avisos' : 'Avisos: $novos novos',
      onPressed: () => context.push(Rotas.avisos),
      icon: Badge(
        isLabelVisible: novos > 0,
        label: Text('$novos'),
        child: Icon(
          novos > 0
              ? Icons.notifications_active_outlined
              : Icons.notifications_outlined,
        ),
      ),
    );
  }
}
