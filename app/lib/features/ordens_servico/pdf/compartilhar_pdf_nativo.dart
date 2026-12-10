import 'dart:typed_data';

import 'package:printing/printing.dart';

/// Android e iPhone: a lista de compartilhamento do próprio sistema.
Future<void> compartilharPdf(
  Uint8List bytes, {
  required String nomeArquivo,
}) async {
  await Printing.sharePdf(bytes: bytes, filename: nomeArquivo);
}
