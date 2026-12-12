import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Lista deitada que também anda com a roda do mouse.
///
/// Por padrão a roda do mouse só rola para cima e para baixo, então numa
/// lista horizontal (como os filtros) ela não fazia nada. Aqui a roda
/// move a lista para o lado. Use só onde não há rolagem vertical por perto,
/// senão a roda deixaria de rolar a tela.
///
/// Quando há mais itens escondidos de um lado, a borda daquele lado mostra
/// um degradê com uma seta. Tocar na seta anda a lista para aquele lado.
class RolagemHorizontal extends StatefulWidget {
  const RolagemHorizontal({super.key, required this.children, this.padding});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  /// Rola a lista até deixar o item de [contexto] no meio dela.
  /// Use com o `context` do próprio item (um `Builder` em volta dele).
  static Future<void> centralizar(BuildContext contexto) {
    return Scrollable.ensureVisible(
      contexto,
      alignment: 0.5,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  State<RolagemHorizontal> createState() => _RolagemHorizontalState();
}

class _RolagemHorizontalState extends State<RolagemHorizontal> {
  final _controle = ScrollController();
  bool _maisEsquerda = false;
  bool _maisDireita = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controle.hasClients) _atualizarBordas(_controle.position);
    });
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  void _atualizarBordas(ScrollMetrics metricas) {
    final esquerda = metricas.pixels > 4;
    final direita = metricas.pixels < metricas.maxScrollExtent - 4;
    if (esquerda == _maisEsquerda && direita == _maisDireita) return;
    setState(() {
      _maisEsquerda = esquerda;
      _maisDireita = direita;
    });
  }

  void _aoRolar(PointerSignalEvent evento) {
    if (evento is! PointerScrollEvent || !_controle.hasClients) return;

    // Gesto já horizontal (touchpad) ou Shift + roda: o Flutter resolve.
    final delta = evento.scrollDelta;
    if (delta.dx.abs() >= delta.dy.abs()) return;
    if (HardwareKeyboard.instance.isShiftPressed) return;

    final posicao = _controle.position;
    final destino = (posicao.pixels + delta.dy)
        .clamp(posicao.minScrollExtent, posicao.maxScrollExtent)
        .toDouble();
    _controle.jumpTo(destino);
  }

  /// Anda uns 70% da largura visível para a esquerda (-1) ou direita (1).
  void _andar(int direcao) {
    if (!_controle.hasClients) return;
    final posicao = _controle.position;
    final destino = (posicao.pixels + direcao * posicao.viewportDimension * 0.7)
        .clamp(posicao.minScrollExtent, posicao.maxScrollExtent)
        .toDouble();
    _controle.animateTo(
      destino,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  Widget _borda({required Key chave, required bool aEsquerda}) {
    final tema = Theme.of(context);
    final fundo = tema.scaffoldBackgroundColor;

    return Positioned(
      key: chave,
      top: 0,
      bottom: 0,
      left: aEsquerda ? 0 : null,
      right: aEsquerda ? null : 0,
      width: 40,
      child: Semantics(
        button: true,
        label: aEsquerda ? 'Ver itens anteriores' : 'Ver mais itens',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _andar(aEsquerda ? -1 : 1),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: aEsquerda
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  end: aEsquerda ? Alignment.centerRight : Alignment.centerLeft,
                  colors: [fundo, fundo.withValues(alpha: 0)],
                ),
              ),
              child: Align(
                alignment: aEsquerda
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Icon(
                  aEsquerda
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  size: 24,
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: _aoRolar,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notificacao) {
          _atualizarBordas(notificacao.metrics);
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notificacao) {
            _atualizarBordas(notificacao.metrics);
            return false;
          },
          child: Stack(
            children: [
              ListView(
                controller: _controle,
                scrollDirection: Axis.horizontal,
                padding: widget.padding,
                children: widget.children,
              ),
              if (_maisEsquerda)
                _borda(
                  chave: const Key('rolagem-mais-esquerda'),
                  aEsquerda: true,
                ),
              if (_maisDireita)
                _borda(
                  chave: const Key('rolagem-mais-direita'),
                  aEsquerda: false,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
