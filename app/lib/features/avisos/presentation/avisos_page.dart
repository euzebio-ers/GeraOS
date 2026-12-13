import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/datas.dart';
import '../../../core/router/rotas.dart';
import '../../ordens_servico/domain/assinatura_os.dart';
import '../../ordens_servico/domain/formatos_os.dart';
import '../data/avisos_repository.dart';
import '../domain/aviso.dart';

/// "agora", "há 5 min", "há 2 h", "ontem", "há 3 dias" ou a data.
String haQuantoTempo(DateTime quando, {DateTime? agora}) {
  final diferenca = (agora ?? DateTime.now()).difference(quando);
  if (diferenca.inMinutes < 1) return 'agora';
  if (diferenca.inHours < 1) return 'há ${diferenca.inMinutes} min';
  if (diferenca.inDays < 1) return 'há ${diferenca.inHours} h';
  if (diferenca.inDays == 1) return 'ontem';
  if (diferenca.inDays < 7) return 'há ${diferenca.inDays} dias';
  return dataCompleta(quando);
}

/// Identifica um aviso na tela, para lembrar quais eram novos.
String _chave(Aviso aviso) =>
    '${aviso.osId}|${aviso.momento.name}|'
    '${aviso.assinadoEm.microsecondsSinceEpoch}';

enum _Filtro {
  todos('Todos'),
  orcamentos('Orçamentos'),
  assinaturas('Assinaturas');

  const _Filtro(this.rotulo);

  final String rotulo;

  bool inclui(Aviso aviso) => switch (this) {
    _Filtro.todos => true,
    _Filtro.orcamentos => aviso.momento == MomentoAssinatura.aprovacao,
    _Filtro.assinaturas => aviso.momento != MomentoAssinatura.aprovacao,
  };
}

enum _Grupo {
  novos('Novos'),
  hoje('Hoje'),
  semana('Nesta semana'),
  antigos('Mais antigos');

  const _Grupo(this.titulo);

  final String titulo;
}

_Grupo _grupoDe(Aviso aviso, Set<String> novos, DateTime agora) {
  if (novos.contains(_chave(aviso))) return _Grupo.novos;
  final local = aviso.assinadoEm.toLocal();
  if (!local.isBefore(DateTime(agora.year, agora.month, agora.day))) {
    return _Grupo.hoje;
  }
  if (agora.difference(local).inDays < 7) return _Grupo.semana;
  return _Grupo.antigos;
}

/// A tela de avisos, no estilo das notificações do YouTube: os novos no
/// topo, depois hoje, a semana e os mais antigos.
class AvisosPage extends ConsumerStatefulWidget {
  const AvisosPage({super.key});

  @override
  ConsumerState<AvisosPage> createState() => _AvisosPageState();
}

class _AvisosPageState extends ConsumerState<AvisosPage> {
  /// Os que eram novos quando a tela abriu. Continuam marcados com o ponto
  /// mesmo depois de o banco registrar que foram vistos.
  Set<String>? _novos;
  _Filtro _filtro = _Filtro.todos;

  void _registrarNovos(List<Aviso> avisos) {
    if (_novos != null) return;
    final novos = {
      for (final aviso in avisos)
        if (aviso.novo) _chave(aviso),
    };
    _novos = novos;
    if (novos.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _marcarVistos());
    }
  }

  Future<void> _marcarVistos() async {
    try {
      await ref.read(avisosRepositoryProvider).marcarVistos();
      if (mounted) ref.invalidate(avisosProvider);
    } on Exception {
      // Sem conexão agora: os avisos continuam novos até a próxima vez.
    }
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(avisosProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Avisos')),
      body: estado.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (erro, pilha) => _Vazio(
          icone: Icons.wifi_off_rounded,
          texto: 'Não foi possível carregar os avisos.',
          acao: OutlinedButton(
            onPressed: () => ref.invalidate(avisosProvider),
            child: const Text('Tentar de novo'),
          ),
        ),
        data: (avisos) {
          _registrarNovos(avisos);
          return _lista(context, avisos);
        },
      ),
    );
  }

  Widget _lista(BuildContext context, List<Aviso> todos) {
    final tema = Theme.of(context);
    final novos = _novos ?? const <String>{};
    final avisos = [
      for (final aviso in todos)
        if (_filtro.inclui(aviso)) aviso,
    ];
    final agora = DateTime.now();
    final grupos = <_Grupo, List<Aviso>>{};
    for (final aviso in avisos) {
      grupos.putIfAbsent(_grupoDe(aviso, novos, agora), () => []).add(aviso);
    }

    return RefreshIndicator(
      onRefresh: () => ref.refresh(avisosProvider.future),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Wrap(
              spacing: 8,
              children: [
                for (final filtro in _Filtro.values)
                  ChoiceChip(
                    label: Text(filtro.rotulo),
                    selected: _filtro == filtro,
                    onSelected: (_) => setState(() => _filtro = filtro),
                  ),
              ],
            ),
          ),
          if (avisos.isEmpty)
            _Vazio(
              icone: Icons.notifications_none_rounded,
              texto: todos.isEmpty
                  ? 'Nenhum aviso por enquanto. Quando o cliente aprovar, '
                        'recusar ou assinar pelo link, aparece aqui.'
                  : 'Nenhum aviso neste filtro.',
            ),
          for (final grupo in _Grupo.values)
            if (grupos[grupo] case final lista?) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  grupo.titulo,
                  style: tema.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              for (final aviso in lista)
                _ItemAviso(
                  aviso: aviso,
                  novo: novos.contains(_chave(aviso)),
                  aoTocar: () => context.push(Rotas.os(aviso.osId)),
                ),
            ],
        ],
      ),
    );
  }
}

class _ItemAviso extends StatelessWidget {
  const _ItemAviso({
    required this.aviso,
    required this.novo,
    required this.aoTocar,
  });

  final Aviso aviso;
  final bool novo;
  final VoidCallback aoTocar;

  String get _frase => switch (aviso.momento) {
    MomentoAssinatura.aprovacao =>
      aviso.recusado
          ? '${aviso.cliente} recusou o orçamento.'
          : '${aviso.cliente} aprovou o orçamento.',
    MomentoAssinatura.entrada =>
      '${aviso.cliente} assinou a entrada do aparelho.',
    MomentoAssinatura.entrega =>
      '${aviso.cliente} assinou a retirada do aparelho.',
  };

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cores = tema.colorScheme;
    final secundario = tema.textTheme.bodySmall?.copyWith(
      color: cores.onSurfaceVariant,
    );
    final observacao = aviso.observacao;
    final (icone, cor) = aviso.recusado
        ? (Icons.close_rounded, cores.error)
        : aviso.momento == MomentoAssinatura.aprovacao
        ? (Icons.check_rounded, cores.primary)
        : (Icons.draw_outlined, cores.secondary);

    return InkWell(
      onTap: aoTocar,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 16, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 16,
              height: 44,
              child: novo
                  ? Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: cores.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            CircleAvatar(
              radius: 22,
              backgroundColor: cor.withValues(alpha: 0.14),
              child: Icon(icone, color: cor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    aviso.titulo,
                    style: tema.textTheme.titleSmall?.copyWith(
                      fontWeight: novo ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(_frase, style: tema.textTheme.bodyMedium),
                  if (observacao != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'Motivo: $observacao',
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${aviso.equipamento} · ${haQuantoTempo(aviso.assinadoEm)}',
                    style: secundario,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: cores.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  formatarNumeroOs(aviso.numero),
                  style: tema.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Vazio extends StatelessWidget {
  const _Vazio({required this.icone, required this.texto, this.acao});

  final IconData icone;
  final String texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      child: Column(
        children: [
          Icon(icone, size: 56, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          if (acao != null) ...[const SizedBox(height: 16), acao!],
        ],
      ),
    );
  }
}
