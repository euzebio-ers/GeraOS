import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../../ordens_servico/data/ordens_servico_repository.dart';
import '../domain/aviso.dart';

/// Os avisos da equipe: respostas e assinaturas do cliente pelo link.
class AvisosRepository {
  AvisosRepository(this._supabase);

  final SupabaseClient _supabase;

  /// Os mais recentes primeiro.
  Future<List<Aviso>> listar() async {
    final linhas = await _supabase.rpc('listar_avisos') as List<dynamic>;
    return [
      for (final linha in linhas) Aviso.deJson(linha as Map<String, dynamic>),
    ];
  }

  /// Tudo o que chegou até agora deixa de ser novo, só para quem marcou.
  Future<void> marcarVistos() async {
    await _supabase.rpc('marcar_avisos_vistos');
  }
}

final avisosRepositoryProvider = Provider<AvisosRepository>(
  (ref) => AvisosRepository(ref.watch(supabaseProvider)),
);

/// Recarrega também quando alguma OS muda no app.
final avisosProvider = FutureProvider.autoDispose<List<Aviso>>((ref) {
  ref.watch(atualizacaoOsProvider);
  return ref.watch(avisosRepositoryProvider).listar();
});
