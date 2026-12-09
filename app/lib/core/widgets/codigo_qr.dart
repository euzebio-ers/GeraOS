import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// QR code desenhado na tela. Sempre preto no fundo branco, mesmo no
/// tema escuro, porque é assim que as câmeras leem com mais facilidade.
class CodigoQr extends StatelessWidget {
  const CodigoQr({super.key, required this.dados, this.tamanho = 220});

  final String dados;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final imagem = QrImage(
      QrCode.fromData(data: dados, errorCorrectLevel: QrErrorCorrectLevel.M),
    );

    return Semantics(
      label: 'QR code do convite',
      image: true,
      child: Container(
        width: tamanho,
        height: tamanho,
        padding: EdgeInsets.all(tamanho / 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: CustomPaint(painter: _PintorQr(imagem)),
      ),
    );
  }
}

/// Pinta cada quadradinho escuro do QR code.
class _PintorQr extends CustomPainter {
  _PintorQr(this.imagem);

  final QrImage imagem;

  @override
  void paint(Canvas canvas, Size size) {
    final quantidade = imagem.moduleCount;
    final lado = size.shortestSide / quantidade;
    final tinta = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;

    for (var linha = 0; linha < quantidade; linha++) {
      for (var coluna = 0; coluna < quantidade; coluna++) {
        if (imagem.isDark(linha, coluna)) {
          canvas.drawRect(
            Rect.fromLTWH(coluna * lado, linha * lado, lado + 0.5, lado + 0.5),
            tinta,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PintorQr antigo) => antigo.imagem != imagem;
}
