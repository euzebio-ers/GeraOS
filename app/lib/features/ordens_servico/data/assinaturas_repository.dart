import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/router/rotas.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../link_cliente/domain/link_cliente.dart';
import '../domain/assinatura_os.dart';
import '../domain/falha_os.dart';

/// Um link de uso único recém-criado. O código só aparece aqui, uma vez.
class LinkCriado {
  const LinkCriado({required this.token, required this.expiraEm});

  final String token;
  final DateTime expiraEm;

  /// O endereço completo, por exemplo "https://geraos.vercel.app/assinar/ab12…".
  String endereco(String origem) => '$origem${Rotas.linkCliente(token)}';
}

/// O lado da assistência nas assinaturas: o link para o cliente e a
/// assinatura no balcão.
class AssinaturasRepository {
  AssinaturasRepository(this._supabase);

  final SupabaseClient _supabase;

  /// Cria o link. Um link novo cancela o anterior da mesma finalidade.
  Future<LinkCriado> criarLink(String osId, FinalidadeLink finalidade) =>
      _executar(() async {
        final linhas = await _supabase.rpc(
          'criar_link_cliente',
          params: {'p_os_id': osId, 'p_finalidade': finalidade.valorBanco},
        ) as List<dynamic>;
        final linha = linhas.single as Map<String, dynamic>;
        return LinkCriado(
          token: linha['token'] as String,
          expiraEm: DateTime.parse(linha['expira_em'] as String),
        );
      });

  /// O cliente assina a entrada ou a entrega na tela da loja.
  Future<void> assinarNoBalcao(
    String osId, {
    required MomentoAssinatura momento,
    required String nome,
    required String tracos,
  }) => _executar(() async {
    await _supabase.rpc(
      'assinar_no_balcao',
      params: {
        'p_os_id': osId,
        'p_momento': momento.valorBanco,
        'p_nome': nome,
        'p_tracos': tracos,
      },
    );
  });

  /// O cliente assina o termo de responsabilidade no balcão. [texto] é o
  /// termo exato que ele leu; o banco guarda o texto e o hash dele.
  Future<void> assinarTermo(
    String clienteId, {
    required String nome,
    required String tracos,
    required String texto,
    required int versao,
  }) => _executar(() async {
    await _supabase.rpc(
      'assinar_termo',
      params: {
        'p_cliente_id': clienteId,
        'p_nome': nome,
        'p_tracos': tracos,
        'p_texto': texto,
        'p_versao': versao,
      },
    );
  });

  Future<T> _executar<T>(Future<T> Function() operacao) async {
    try {
      return await operacao();
    } on PostgrestException catch (erro) {
      throw FalhaOs.de(erro);
    } on Exception {
      throw const FalhaOs(
        'Não foi possível concluir. Verifique sua conexão e tente novamente.',
      );
    }
  }
}

final assinaturasRepositoryProvider = Provider<AssinaturasRepository>(
  (ref) => AssinaturasRepository(ref.watch(supabaseProvider)),
);
