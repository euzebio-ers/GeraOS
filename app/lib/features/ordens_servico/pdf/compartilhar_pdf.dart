import 'dart:typed_data';

import 'compartilhar_pdf_nativo.dart'
    if (dart.library.js_interop) 'compartilhar_pdf_web.dart'
    as plataforma;

/// Abre a lista do aparelho para compartilhar o PDF (WhatsApp, e-mail,
/// Drive…), com [texto] junto, quando houver. No navegador que não tem essa
/// lista, baixa o arquivo e devolve `false`.
Future<bool> compartilharPdf(
  Uint8List bytes, {
  required String nomeArquivo,
  String? texto,
}) => plataforma.compartilharPdf(bytes, nomeArquivo: nomeArquivo, texto: texto);
