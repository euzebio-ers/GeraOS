import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/estado_autenticacao.dart';
import '../domain/membro_atual.dart';
import 'organizacao_repository.dart';

enum SituacaoOrganizacao {
  carregando,
  semOrganizacao,

  /// A pessoa foi desativada pelo administrador e não está em outra empresa.
  acessoRemovido,
  pronta,
  erro,
}

/// Diz se a pessoa logada já tem organização e avisa quando isso muda.
abstract class EstadoOrganizacao extends ChangeNotifier {
  SituacaoOrganizacao get situacao;
  MembroAtual? get membro;
  Future<void> recarregar();

  /// Nome da empresa que desativou a pessoa, quando a situação é
  /// [SituacaoOrganizacao.acessoRemovido].
  String? get empresaRemovida => null;

  /// Busca o membro de novo sem passar por "carregando", para refletir
  /// mudanças (como o nome da empresa) sem tirar a pessoa da tela atual.
  /// A versão real faz a busca; esta, usada nos testes, não faz nada.
  Future<void> atualizarMembro() async {}
}

class EstadoOrganizacaoSupabase extends EstadoOrganizacao {
  EstadoOrganizacaoSupabase(this._repositorio, this._auth) {
    _auth.addListener(_aoMudarLogin);
    _aoMudarLogin();
    _cicloDoApp = AppLifecycleListener(onResume: _conferirAcesso);
  }

  final OrganizacaoRepository _repositorio;
  final EstadoAutenticacao _auth;
  late final AppLifecycleListener _cicloDoApp;

  SituacaoOrganizacao _situacao = SituacaoOrganizacao.carregando;
  MembroAtual? _membro;
  String? _empresaRemovida;
  String? _usuarioCarregado;
  bool _descartado = false;

  @override
  SituacaoOrganizacao get situacao => _situacao;

  @override
  MembroAtual? get membro => _membro;

  @override
  String? get empresaRemovida => _empresaRemovida;

  void _aoMudarLogin() {
    final usuarioId = _auth.usuarioId;
    if (usuarioId == _usuarioCarregado) return;
    _usuarioCarregado = usuarioId;

    if (usuarioId == null) {
      _membro = null;
      _empresaRemovida = null;
      _alterar(SituacaoOrganizacao.carregando);
    } else {
      recarregar();
    }
  }

  @override
  Future<void> recarregar() async {
    _alterar(SituacaoOrganizacao.carregando);
    try {
      _membro = await _repositorio.buscarMembroAtual();
      _empresaRemovida = _membro == null
          ? await _repositorio.empresaQueRemoveuAcesso()
          : null;
      _alterar(
        _membro != null
            ? SituacaoOrganizacao.pronta
            : _empresaRemovida != null
            ? SituacaoOrganizacao.acessoRemovido
            : SituacaoOrganizacao.semOrganizacao,
      );
    } on Exception catch (erro) {
      if (kDebugMode) {
        debugPrint('EstadoOrganizacao: falha ao buscar o membro: $erro');
      }
      _alterar(SituacaoOrganizacao.erro);
    }
  }

  @override
  Future<void> atualizarMembro() async {
    try {
      final membro = await _repositorio.buscarMembroAtual();
      if (_descartado || membro == null) return;
      _membro = membro;
      _situacao = SituacaoOrganizacao.pronta;
      notifyListeners();
    } on Exception catch (erro) {
      if (kDebugMode) {
        debugPrint('EstadoOrganizacao: falha ao atualizar o membro: $erro');
      }
    }
  }

  /// Ao voltar para o app, confere se o acesso continua valendo: o
  /// administrador pode ter desativado a pessoa enquanto isso.
  Future<void> _conferirAcesso() async {
    if (_situacao != SituacaoOrganizacao.pronta) return;
    try {
      final membro = await _repositorio.buscarMembroAtual();
      if (!_descartado && membro == null) await recarregar();
    } on Exception catch (erro) {
      if (kDebugMode) {
        debugPrint('EstadoOrganizacao: falha ao conferir o acesso: $erro');
      }
    }
  }

  void _alterar(SituacaoOrganizacao nova) {
    if (_descartado) return;
    _situacao = nova;
    notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    _cicloDoApp.dispose();
    _auth.removeListener(_aoMudarLogin);
    super.dispose();
  }
}

final estadoOrganizacaoProvider = Provider<EstadoOrganizacao>((ref) {
  final estado = EstadoOrganizacaoSupabase(
    ref.watch(organizacaoRepositoryProvider),
    ref.watch(estadoAutenticacaoProvider),
  );
  ref.onDispose(estado.dispose);
  return estado;
});

/// O membro logado. Diferente de `estadoOrganizacaoProvider`, as telas
/// que usam este provider são redesenhadas quando o membro muda.
final membroAtualProvider = Provider<MembroAtual?>((ref) {
  final estado = ref.watch(estadoOrganizacaoProvider);
  void aoMudar() => ref.invalidateSelf();
  estado.addListener(aoMudar);
  ref.onDispose(() => estado.removeListener(aoMudar));
  return estado.membro;
});

/// Os dados completos da empresa do membro logado.
final dadosEmpresaProvider = FutureProvider.autoDispose((ref) {
  final membro = ref.watch(membroAtualProvider);
  if (membro == null) throw StateError('Nenhuma empresa carregada.');
  return ref
      .watch(organizacaoRepositoryProvider)
      .buscarDadosEmpresa(membro.organizacaoId);
});
