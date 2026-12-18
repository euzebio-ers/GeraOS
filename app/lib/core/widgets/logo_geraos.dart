import 'package:flutter/material.dart';

/// A marca do GeraOS: a ficha com o check, o mesmo desenho do ícone da aba.
/// Desenhada em código, fica nítida em qualquer tamanho.
class LogoGeraOS extends StatefulWidget {
  const LogoGeraOS({super.key, this.tamanho = 32, this.animado = false});

  final double tamanho;

  /// Entra crescendo e desenha o check (usado no login). Quem pediu menos
  /// movimento nas configurações do aparelho vê o logo pronto.
  final bool animado;

  @override
  State<LogoGeraOS> createState() => _LogoGeraOSState();
}

class _LogoGeraOSState extends State<LogoGeraOS>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final semAnimacao = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!widget.animado || semAnimacao) {
      _controle.value = 1;
    } else if (_controle.value == 0 && !_controle.isAnimating) {
      _controle.forward();
    }
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'GeraOS',
      image: true,
      child: SizedBox.square(
        dimension: widget.tamanho,
        child: AnimatedBuilder(
          animation: _controle,
          builder: (context, _) =>
              CustomPaint(painter: PintorLogo(_controle.value)),
        ),
      ),
    );
  }
}

/// Desenha o logo numa grade de 32 x 32, ampliada para o tamanho pedido.
/// [progresso] vai de 0 (nada) a 1 (logo completo).
class PintorLogo extends CustomPainter {
  PintorLogo(this.progresso);

  final double progresso;

  static const verde = Color(0xFF0B7A62);

  @override
  void paint(Canvas canvas, Size size) {
    final entrada = const Interval(
      0,
      0.55,
      curve: Curves.easeOutBack,
    ).transform(progresso);
    final traco = const Interval(
      0.5,
      1,
      curve: Curves.easeOutCubic,
    ).transform(progresso);
    final opacidade = const Interval(0, 0.3).transform(progresso);

    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale((0.6 + 0.4 * entrada) * size.width / 32)
      ..translate(-16, -16);

    final fundo = Paint()..color = verde.withValues(alpha: opacidade);
    final branco = Paint()..color = Colors.white.withValues(alpha: opacidade);
    final contorno = Paint()
      ..color = verde.withValues(alpha: opacidade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 32, 32),
        const Radius.circular(7),
      ),
      fundo,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(9, 7, 14, 19),
        const Radius.circular(2.5),
      ),
      branco,
    );
    final presilha = RRect.fromRectAndRadius(
      const Rect.fromLTWH(12.5, 5, 7, 4),
      const Radius.circular(1.5),
    );
    canvas
      ..drawRRect(presilha, branco)
      ..drawRRect(presilha, contorno);

    if (traco > 0) {
      final check = Path()
        ..moveTo(12, 16.5)
        ..lineTo(15, 19.5)
        ..lineTo(20.5, 13.5);
      final parcial = Path();
      for (final medida in check.computeMetrics()) {
        parcial.addPath(
          medida.extractPath(0, medida.length * traco),
          Offset.zero,
        );
      }
      canvas.drawPath(
        parcial,
        Paint()
          ..color = verde
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(PintorLogo antigo) => antigo.progresso != progresso;
}
