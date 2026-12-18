import 'dart:js_interop';
import 'dart:typed_data';

import 'package:printing/printing.dart';
import 'package:web/web.dart' as web;

/// Navegador: usa a lista de compartilhamento do aparelho (Web Share), que
/// existe no celular e em alguns computadores. Onde ela não existe, baixa
/// o PDF e devolve `false`.
Future<bool> compartilharPdf(
  Uint8List bytes, {
  required String nomeArquivo,
  String? texto,
}) async {
  final arquivo = web.File(
    <JSAny>[bytes.toJS].toJS,
    nomeArquivo,
    web.FilePropertyBag(type: 'application/pdf'),
  );
  final dados = texto == null
      ? web.ShareData(files: <web.File>[arquivo].toJS, title: nomeArquivo)
      : web.ShareData(
          files: <web.File>[arquivo].toJS,
          title: nomeArquivo,
          text: texto,
        );

  if (_podeCompartilhar(dados)) {
    try {
      await web.window.navigator.share(dados).toDart;
    } on Object {
      // A pessoa fechou a lista sem escolher: não é erro.
    }
    return true;
  }

  await Printing.sharePdf(bytes: bytes, filename: nomeArquivo);
  return false;
}

/// Navegadores sem Web Share nem têm `canShare`; aí a chamada falha.
bool _podeCompartilhar(web.ShareData dados) {
  try {
    return web.window.navigator.canShare(dados);
  } on Object {
    return false;
  }
}
