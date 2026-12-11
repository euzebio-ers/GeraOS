import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/formatting/busca.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../domain/campo_laudo.dart';
import '../domain/dados_item.dart';
import '../domain/falha_os.dart';
import '../domain/faturamento.dart';
import '../domain/filtro_status.dart';
import '../domain/nova_os.dart';
import '../domain/os_detalhe.dart';
import '../domain/os_resumo.dart';
import '../domain/status_os.dart';
import '../domain/sugestoes_equipamento.dart';

/// Resultado da criação de uma OS.
typedef OsCriada = ({String id, int numero});

/// A OS não existe ou é de outra organização.
class OsNaoEncontrada implements Exception {
  const OsNaoEncontrada();
}

class OrdensServicoRepository {
  OrdensServicoRepository(this._supabase);

  final SupabaseClient _supabase;

  /// Quantas OS são buscadas de cada vez.
  static const tamanhoPagina = 30;

  static final _buscaPorNumero = RegExp(r'^#?(\d{1,7})$');
  static final _caracteresDoFiltro = RegExp(r'[,()*%\\"]');

  /// Cria a OS (e o cliente, se for novo) numa única transação no banco.
  Future<OsCriada> criarDigitada(NovaOs os) async {
    final linha = await _supabase.rpc(
      'criar_os_digitada',
      params: os.paraParametros(),
    ) as Map<String, dynamic>;

    return (
      id: linha['id'] as String,
      numero: (linha['numero'] as num).toInt(),
    );
  }

  /// Uma página de OS, das mais recentes para as mais antigas.
  /// Com `limite`, a página tem esse tamanho em vez de `tamanhoPagina`.
  Future<List<OsResumo>> listar({
    FiltroStatus filtro = FiltroStatus.todas,
    String busca = '',
    int pagina = 0,
    int? limite,
    String? clienteId,
  }) async {
    var consulta = _supabase
        .from('ordens_servico_resumo')
        .select(
          'id, numero, status, equipamento, valor_total, '
          'quantidade_itens, cliente_id, cliente_nome, criado_em',
        );

    if (filtro != FiltroStatus.todas) {
      consulta = consulta.inFilter('status', [
        for (final status in filtro.status) status.valorBanco,
      ]);
    }

    if (clienteId != null) consulta = consulta.eq('cliente_id', clienteId);

    final termo = busca.trim();
    if (termo.isNotEmpty) {
      final numero = _buscaPorNumero.firstMatch(termo);
      if (numero != null) {
        consulta = consulta.eq('numero', int.parse(numero.group(1)!));
      } else {
        final seguro = paraBusca(termo.replaceAll(_caracteresDoFiltro, ' '));
        if (seguro.isNotEmpty) {
          consulta = consulta.ilike('busca', '%$seguro%');
        }
      }
    }

    final tamanho = limite ?? tamanhoPagina;
    final inicio = pagina * tamanho;
    final linhas = await consulta
        .order('criado_em', ascending: false)
        .order('numero', ascending: false)
        .range(inicio, inicio + tamanho - 1);
    return linhas.map(OsResumo.deJson).toList();
  }

  /// Aparelhos já atendidos pela empresa, do mais usado para o menos usado.
  Future<List<SugestaoEquipamento>> sugestoesEquipamentos() async {
    final linhas =
        await _supabase.rpc('sugestoes_equipamentos') as List<dynamic>;
    return [
      for (final linha in linhas.cast<Map<String, dynamic>>())
        SugestaoEquipamento.deJson(linha),
    ];
  }

  /// Quantidade de OS em cada status.
  Future<Map<StatusOs, int>> contarPorStatus() async {
    final linhas = await _supabase.rpc('contar_os_por_status') as List<dynamic>;
    return {
      for (final linha in linhas.cast<Map<String, dynamic>>())
        StatusOs.doBanco(linha['status'] as String):
            (linha['quantidade'] as num).toInt(),
    };
  }

  /// Faturamento do mês atual. Só administradores (RN002).
  Future<Faturamento> faturamentoDoMes() async {
    final dados = await _supabase.rpc('faturamento_do_mes');
    return Faturamento.deJson(dados as Map<String, dynamic>);
  }

  /// A OS completa: cliente, itens e histórico.
  Future<OsDetalhe> buscarDetalhe(String id) async {
    final dados = await _supabase.rpc('detalhe_os', params: {'p_os_id': id});
    if (dados == null) throw const OsNaoEncontrada();
    return OsDetalhe.deJson(dados as Map<String, dynamic>);
  }

  /// Muda o status pela função do banco, que valida a transição (RN007)
  /// e registra o histórico (RN006).
  Future<void> alterarStatus(
    String osId,
    StatusOs novo, {
    String? observacao,
  }) => _alterar(
    () => _supabase.rpc(
      'alterar_status_os',
      params: {
        'p_os_id': osId,
        'p_novo_status': novo.valorBanco,
        'p_observacao': ?observacao,
      },
    ),
  );

  Future<void> salvarDiagnostico(String osId, String? diagnostico) => _alterar(
    () => _supabase
        .from('ordens_servico')
        .update({'diagnostico': diagnostico})
        .eq('id', osId),
  );

  Future<void> salvarGarantia(String osId, bool temGarantia) => _alterar(
    () => _supabase
        .from('ordens_servico')
        .update({'tem_garantia': temGarantia})
        .eq('id', osId),
  );

  /// Número de série, estado na chegada ou serviço realizado.
  /// `null` apaga o campo.
  Future<void> salvarCampoLaudo(String osId, CampoLaudo campo, String? valor) =>
      _alterar(
        () => _supabase
            .from('ordens_servico')
            .update({campo.coluna: valor})
            .eq('id', osId),
      );

  /// Desconto em reais (`valor`) ou em porcentagem (`percentual`). Com
  /// porcentagem, o banco calcula o valor em reais e o refaz sempre que os
  /// itens mudam. O total é recalculado pelo banco (RN008).
  Future<void> salvarDesconto(
    String osId, {
    double? valor,
    double? percentual,
  }) => _alterar(
    () => _supabase
        .from('ordens_servico')
        .update(
          percentual != null
              ? {'desconto_percentual': percentual}
              : {'desconto': valor ?? 0, 'desconto_percentual': null},
        )
        .eq('id', osId),
  );

  /// Inclui (sem id) ou altera (com id) um item da OS.
  Future<void> salvarItem(String osId, DadosItem item) => _alterar(() {
    final id = item.id;
    if (id == null) {
      return _supabase.from('itens_os').insert({
        ...item.paraJson(),
        'os_id': osId,
      });
    }
    return _supabase.from('itens_os').update(item.paraJson()).eq('id', id);
  });

  Future<void> removerItem(String itemId) =>
      _alterar(() => _supabase.from('itens_os').delete().eq('id', itemId));

  /// Executa uma alteração e traduz os erros para `FalhaOs`.
  Future<void> _alterar(Future<Object?> Function() operacao) async {
    try {
      await operacao();
    } on PostgrestException catch (erro) {
      throw FalhaOs.de(erro);
    } on Exception {
      throw const FalhaOs(
        'Não foi possível salvar. Verifique sua conexão e tente novamente.',
      );
    }
  }
}

final ordensServicoRepositoryProvider = Provider<OrdensServicoRepository>(
  (ref) => OrdensServicoRepository(ref.watch(supabaseProvider)),
);

/// Avisa as telas que as OS mudaram (uma foi criada ou alterada).
class AtualizacaoOs extends Notifier<int> {
  @override
  int build() => 0;

  void avisar() => state++;
}

final atualizacaoOsProvider = NotifierProvider<AtualizacaoOs, int>(
  AtualizacaoOs.new,
);

/// Contagem por status, refeita sempre que as OS mudam.
final contagemStatusProvider = FutureProvider.autoDispose<Map<StatusOs, int>>((
  ref,
) {
  ref.watch(atualizacaoOsProvider);
  return ref.watch(ordensServicoRepositoryProvider).contarPorStatus();
});

/// O detalhe de uma OS, refeito sempre que as OS mudam.
final detalheOsProvider = FutureProvider.autoDispose.family<OsDetalhe, String>((
  ref,
  id,
) {
  ref.watch(atualizacaoOsProvider);
  return ref.watch(ordensServicoRepositoryProvider).buscarDetalhe(id);
});

/// As 3 OS mais recentes, para a Início.
final ultimasOsProvider = FutureProvider.autoDispose<List<OsResumo>>((ref) {
  ref.watch(atualizacaoOsProvider);
  return ref.watch(ordensServicoRepositoryProvider).listar(limite: 3);
});

/// Faturamento do mês, para o administrador.
final faturamentoProvider = FutureProvider.autoDispose<Faturamento>((ref) {
  ref.watch(atualizacaoOsProvider);
  return ref.watch(ordensServicoRepositoryProvider).faturamentoDoMes();
});

/// Aparelhos já atendidos pela empresa, para o autocompletar da Nova OS.
final sugestoesEquipamentosProvider =
    FutureProvider.autoDispose<List<SugestaoEquipamento>>((ref) {
      ref.watch(atualizacaoOsProvider);
      return ref.watch(ordensServicoRepositoryProvider).sugestoesEquipamentos();
    });

/// O histórico de OS de um cliente, para a ficha dele.
final osDoClienteProvider = FutureProvider.autoDispose
    .family<List<OsResumo>, String>((ref, clienteId) {
      ref.watch(atualizacaoOsProvider);
      return ref
          .watch(ordensServicoRepositoryProvider)
          .listar(clienteId: clienteId, limite: 50);
    });
