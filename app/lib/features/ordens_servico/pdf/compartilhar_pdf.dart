import 'dart:typed_data';

import 'compartilhar_pdf_nativo.dart'
    if (dart.library.js_interop) 'compartilhar_pdf_web.dart'
    as plataforma;

/// Abre a lista do aparelho para compartilhar o PDF (WhatsApp, e-mail,
/// Drive…). No navegador que não tem essa lista, baixa o arquivo.
Future<void> compartilharPdf(Uint8List bytes, {required String nomeArquivo}) =>
    plataforma.compartilharPdf(bytes, nomeArquivo: nomeArquivo);
