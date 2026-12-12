import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';

/// Erro ao salvar ou apagar a assinatura.
class FalhaMinhaAssinatura implements Exception {
  const FalhaMinhaAssinatura(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// A assinatura da pessoa logada, usada nos PDFs no espaço da assistência.
class MinhaAssinaturaRepository {
  MinhaAssinaturaRepository(this._supabase);

  final SupabaseClient _supabase;

  /// Os traços da assinatura, ou `null` se ainda não cadastrou.
  Future<String?> buscar() async {
    final usuarioId = _supabase.auth.currentUser?.id;
    if (usuarioId == null) return null;

    final linha = await _supabase
        .from('membros')
        .select('assinatura')
        .eq('usuario_id', usuarioId)
        .eq('ativo', true)
        .maybeSingle();
    return linha?['assinatura'] as String?;
  }

  /// Salva a assinatura. `null` apaga.
  Future<void> salvar(String? tracos) async {
    try {
      await _supabase.rpc(
        'salvar_minha_assinatura',
        params: {'p_tracos': tracos},
      );
    } on Exception {
      throw const FalhaMinhaAssinatura(
        'Não foi possível salvar a assinatura. Tente novamente.',
      );
    }
  }
}

final minhaAssinaturaRepositoryProvider = Provider<MinhaAssinaturaRepository>(
  (ref) => MinhaAssinaturaRepository(ref.watch(supabaseProvider)),
);

final minhaAssinaturaProvider = FutureProvider.autoDispose<String?>(
  (ref) => ref.watch(minhaAssinaturaRepositoryProvider).buscar(),
);
