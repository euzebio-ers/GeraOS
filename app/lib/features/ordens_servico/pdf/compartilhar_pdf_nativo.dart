import 'dart:typed_data';

import 'package:printing/printing.dart';

/// Android e iPhone: a lista de compartilhamento do próprio sistema.
Future<bool> compartilharPdf(
  Uint8List bytes, {
  required String nomeArquivo,
  String? texto,
}) async {
  await Printing.sharePdf(bytes: bytes, filename: nomeArquivo, body: texto);
  return true;
}
