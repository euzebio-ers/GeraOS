import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/preferences/preferencias.dart';

/// Diz se o tutorial já foi visto neste aparelho.
final tutorialVistoProvider = NotifierProvider<TutorialVisto, bool>(
  TutorialVisto.new,
);

class TutorialVisto extends Notifier<bool> {
  static const _chave = 'tutorial_visto';

  @override
  bool build() => ref.watch(preferenciasProvider).getBool(_chave) ?? false;

  Future<void> concluir() async {
    state = true;
    await ref.read(preferenciasProvider).setBool(_chave, true);
  }
}
