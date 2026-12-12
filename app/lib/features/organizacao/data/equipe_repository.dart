import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../domain/equipe.dart';

/// Erro da tela Equipe, já em português para mostrar na tela.
class FalhaEquipe implements Exception {
  const FalhaEquipe(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

class EquipeRepository {
  EquipeRepository(this._supabase);

  final SupabaseClient _supabase;

  /// Todos da empresa, com e-mail e papel. Ativos primeiro.
  Future<List<MembroEquipe>> listarMembros() async {
    final linhas = await _supabase.rpc('listar_equipe') as List<dynamic>;
    return linhas
        .cast<Map<String, dynamic>>()
        .map(MembroEquipe.deJson)
        .toList();
  }

  /// Convites que ainda não foram usados, cancelados nem venceram.
  Future<List<ConvitePendente>> listarConvitesPendentes() async {
    final linhas = await _supabase
        .from('convites')
        .select('id, criado_em, expira_em')
        .isFilter('usado_em', null)
        .isFilter('cancelado_em', null)
        .gt('expira_em', DateTime.now().toUtc().toIso8601String())
        .order('criado_em', ascending: false);
    return linhas.map(ConvitePendente.deJson).toList();
  }

  Future<ConviteCriado> criarConvite() => _executar(() async {
    final linhas = await _supabase.rpc('criar_convite') as List<dynamic>;
    return ConviteCriado.deJson(linhas.first as Map<String, dynamic>);
  });

  Future<void> cancelarConvite(String conviteId) => _executar(() async {
    await _supabase.rpc(
      'cancelar_convite',
      params: {'p_convite_id': conviteId},
    );
  });

  /// Desativa (ou reativa) alguém da equipe. O banco recusa deixar a
  /// empresa sem nenhum administrador ativo.
  Future<void> definirAtivo(String membroId, {required bool ativo}) =>
      _executar(() async {
        final linhas = await _supabase
            .from('membros')
            .update({'ativo': ativo})
            .eq('id', membroId)
            .select('id');
        if (linhas.isEmpty) {
          throw const FalhaEquipe('Só administradores alteram a equipe.');
        }
      });

  /// O que o link de um convite mostra. Null se ele não vale mais.
  Future<ConviteRecebido?> verConvite(String token) async {
    final dados = await _supabase.rpc(
      'ver_convite',
      params: {'p_token': token},
    );
    if (dados == null) return null;
    return ConviteRecebido.deJson(dados as Map<String, dynamic>);
  }

  /// Entra na empresa do convite, com o nome informado.
  Future<void> aceitarConvite(String token, {required String nome}) =>
      _executar(() async {
        await _supabase.rpc(
          'aceitar_convite',
          params: {'p_token': token, 'p_nome': nome.trim()},
        );
      });

  /// Executa e traduz os erros para `FalhaEquipe`.
  /// Cria a conta do técnico e manda o e-mail de convite. Quem faz isso é
  /// a Edge Function `cadastrar-tecnico`, no servidor.
  Future<void> cadastrarTecnico({
    required String nome,
    required String email,
    required String destino,
  }) async {
    try {
      await _supabase.functions.invoke(
        'cadastrar-tecnico',
        body: {'nome': nome, 'email': email, 'destino': destino},
      );
    } on FunctionException catch (erro) {
      final detalhes = erro.details;
      final mensagem = detalhes is Map ? detalhes['erro'] as String? : null;
      throw FalhaEquipe(
        mensagem ?? 'Não foi possível cadastrar. Tente novamente.',
      );
    } on Exception {
      throw const FalhaEquipe(
        'Não foi possível cadastrar. Verifique sua conexão e tente novamente.',
      );
    }
  }

  Future<T> _executar<T>(Future<T> Function() operacao) async {
    try {
      return await operacao();
    } on FalhaEquipe {
      rethrow;
    } on PostgrestException catch (erro) {
      throw switch (erro.code) {
        'P0001' when erro.message.contains('já pertence') => const FalhaEquipe(
          'Esta conta já é de outra empresa. Saia e crie uma conta com '
          'outro e-mail para entrar nesta equipe.',
        ),
        'P0001' || 'P0002' || '42501' => FalhaEquipe(erro.message),
        _ => const FalhaEquipe('Não foi possível concluir. Tente novamente.'),
      };
    } on Exception {
      throw const FalhaEquipe(
        'Não foi possível concluir. Verifique sua conexão e tente novamente.',
      );
    }
  }
}

final equipeRepositoryProvider = Provider<EquipeRepository>(
  (ref) => EquipeRepository(ref.watch(supabaseProvider)),
);

final membrosEquipeProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(equipeRepositoryProvider).listarMembros(),
);

final convitesPendentesProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(equipeRepositoryProvider).listarConvitesPendentes(),
);

final conviteRecebidoProvider = FutureProvider.autoDispose
    .family<ConviteRecebido?, String>(
      (ref, token) => ref.watch(equipeRepositoryProvider).verConvite(token),
    );
