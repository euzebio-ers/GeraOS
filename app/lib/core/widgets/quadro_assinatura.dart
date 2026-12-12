import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Tamanho do "papel" da assinatura. Os traços são guardados nessa escala,
/// seja qual for o tamanho da tela, e desenhados em qualquer tamanho depois.
const larguraAssinatura = 1000.0;
const alturaAssinatura = 300.0;

/// Os traços de uma assinatura. Vira texto no formato de caminho do SVG
/// ("M10 20 L30 40 ..."), que o banco guarda e o PDF desenha.
class ControleAssinatura extends ChangeNotifier {
  final List<List<Offset>> _tracos = [];

  /// Menos de 3 pontos não é uma assinatura (um toque solto, por exemplo).
  bool get vazio => _tracos.fold<int>(0, (soma, t) => soma + t.length) < 3;

  List<List<Offset>> get tracos => List.unmodifiable(_tracos);

  void _comecar(Offset ponto) {
    _tracos.add([ponto]);
    notifyListeners();
  }

  void _continuar(Offset ponto) {
    if (_tracos.isEmpty) return;
    final atual = _tracos.last;
    // Pontos colados não mudam o desenho e só aumentam o texto.
    if ((atual.last - ponto).distance < 2) return;
    atual.add(ponto);
    notifyListeners();
  }

  void limpar() {
    _tracos.clear();
    notifyListeners();
  }

  /// A assinatura como texto, ou `null` se ainda não há assinatura.
  String? get comoTexto {
    if (vazio) return null;
    return _tracos
        .map(
          (traco) => [
            'M${traco.first.dx.round()} ${traco.first.dy.round()}',
            for (final ponto in traco.skip(1))
              'L${ponto.dx.round()} ${ponto.dy.round()}',
          ].join(' '),
        )
        .join(' ');
  }
}

/// Lê o texto "M10 20 L30 40 ..." de volta para traços.
List<List<Offset>> lerTracos(String texto) {
  final tracos = <List<Offset>>[];
  final comando = RegExp(r'([ML])\s*(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)');
  for (final m in comando.allMatches(texto)) {
    final ponto = Offset(double.parse(m.group(2)!), double.parse(m.group(3)!));
    if (m.group(1) == 'M' || tracos.isEmpty) {
      tracos.add([ponto]);
    } else {
      tracos.last.add(ponto);
    }
  }
  return tracos;
}

/// Quadro onde a pessoa assina com o dedo ou o mouse.
class QuadroAssinatura extends StatelessWidget {
  const QuadroAssinatura({super.key, required this.controle});

  final ControleAssinatura controle;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return AspectRatio(
      aspectRatio: larguraAssinatura / alturaAssinatura,
      child: LayoutBuilder(
        builder: (context, limites) {
          final escala = larguraAssinatura / limites.maxWidth;
          Offset noPapel(Offset local) => Offset(
            (local.dx * escala).clamp(0.0, larguraAssinatura).toDouble(),
            (local.dy * escala).clamp(0.0, alturaAssinatura).toDouble(),
          );

          return RawGestureDetector(
            gestures: {
              _ArrastoImediato:
                  GestureRecognizerFactoryWithHandlers<_ArrastoImediato>(
                    _ArrastoImediato.new,
                    (arrasto) => arrasto
                      ..onStart = (d) {
                        controle._comecar(noPapel(d.localPosition));
                      }
                      ..onUpdate = (d) {
                        controle._continuar(noPapel(d.localPosition));
                      },
                  ),
            },
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerLowest,
                border: Border.all(color: tema.colorScheme.outline),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListenableBuilder(
                listenable: controle,
                builder: (context, _) => Stack(
                  children: [
                    if (controle.vazio)
                      Center(
                        child: Text(
                          'Assine aqui',
                          style: tema.textTheme.bodyLarge?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: CustomPaint(
                        painter: PintorAssinatura(
                          controle.tracos,
                          cor: tema.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Mostra uma assinatura já salva.
class DesenhoAssinatura extends StatelessWidget {
  const DesenhoAssinatura({super.key, required this.tracos, this.cor});

  /// O texto "M10 20 L30 40 ..." guardado no banco.
  final String tracos;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: larguraAssinatura / alturaAssinatura,
      child: CustomPaint(
        painter: PintorAssinatura(
          lerTracos(tracos),
          cor: cor ?? Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

/// Desenha os traços na escala do quadro.
class PintorAssinatura extends CustomPainter {
  PintorAssinatura(this.tracos, {required this.cor});

  final List<List<Offset>> tracos;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final escala = size.width / larguraAssinatura;
    final pincel = Paint()
      ..color = cor
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final traco in tracos) {
      final caminho = Path()
        ..moveTo(traco.first.dx * escala, traco.first.dy * escala);
      for (final ponto in traco.skip(1)) {
        caminho.lineTo(ponto.dx * escala, ponto.dy * escala);
      }
      if (traco.length == 1) {
        canvas.drawCircle(traco.first * escala, 1.5, pincel);
      } else {
        canvas.drawPath(caminho, pincel);
      }
    }
  }

  @override
  bool shouldRepaint(PintorAssinatura antigo) => true;
}

/// Arrasto que começa já no toque: sem isso, um traço vertical seria
/// entendido como rolagem da página, e a assinatura não sairia.
class _ArrastoImediato extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
