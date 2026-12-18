import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../domain/link_cliente.dart';

/// Erro mostrado ao cliente na página do link.
class FalhaLinkCliente implements Exception {
  const FalhaLinkCliente(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// O link de uso único que o cliente abre sem login.
class LinkClienteRepository {
  LinkClienteRepository(this._supabase);

  final SupabaseClient _supabase;

  /// `null` se o código não existe.
  Future<LinkCliente?> ver(String token) async {
    final dados = await _supabase.rpc(
      'ver_link_cliente',
      params: {'p_token': token},
    );
    if (dados == null) return null;
    return LinkCliente.deJson(dados as Map<String, dynamic>);
  }

  /// Aprova ou recusa o orçamento (`aprovado`), ou assina a entrada ou a
  /// entrega. `tracos` é o desenho da assinatura. Com [termoTexto], o
  /// cliente também aceita o termo de responsabilidade, com o mesmo desenho.
  Future<void> responder(
    String token, {
    required String nome,
    String? tracos,
    bool? aprovado,
    String? observacao,
    String? termoTexto,
    int? termoVersao,
  }) async {
    try {
      await _supabase.rpc(
        'responder_link_cliente',
        params: {
          'p_token': token,
          'p_nome': nome,
          'p_tracos': tracos,
          'p_aprovado': aprovado,
          'p_observacao': observacao,
          'p_termo_texto': termoTexto,
          'p_termo_versao': termoVersao,
        },
      );
    } on PostgrestException catch (erro) {
      throw switch (erro.code) {
        'P0001' || 'P0002' => FalhaLinkCliente(erro.message),
        _ => const FalhaLinkCliente(
          'Não foi possível enviar. Tente novamente.',
        ),
      };
    } on Exception {
      throw const FalhaLinkCliente(
        'Não foi possível enviar. Verifique sua conexão e tente novamente.',
      );
    }
  }
}

final linkClienteRepositoryProvider = Provider<LinkClienteRepository>(
  (ref) => LinkClienteRepository(ref.watch(supabaseProvider)),
);

final linkClienteProvider = FutureProvider.autoDispose
    .family<LinkCliente?, String>(
      (ref, token) => ref.watch(linkClienteRepositoryProvider).ver(token),
    );
