import 'package:flutter/services.dart';

/// Só os dígitos de um texto: "(71) 99234-1180" → "71992341180".
String apenasDigitos(String texto) => texto.replaceAll(RegExp(r'\D'), '');

/// Converte o telefone digitado para o formato do banco (E.164).
///
/// Aceita números brasileiros com DDD, com ou sem o +55.
/// Devolve `null` se não for um telefone válido.
String? telefoneParaE164(String texto) {
  var digitos = apenasDigitos(texto);

  // "+55 71 99234-1180": tira o código do país para conferir o resto.
  if (digitos.length > 11 && digitos.startsWith('55')) {
    digitos = digitos.substring(2);
  }

  // DDD (2 dígitos) + número fixo (8) ou celular (9).
  if (digitos.length != 10 && digitos.length != 11) return null;
  // Nenhum DDD começa com 0.
  if (digitos.startsWith('0')) return null;
  // Celular, no Brasil, começa com 9.
  if (digitos.length == 11 && digitos[2] != '9') return null;

  return '+55$digitos';
}

/// Formata um telefone do banco para exibir: "+5571992341180" → "(71) 99234-1180".
String formatarTelefone(String e164) {
  final digitos = apenasDigitos(e164);
  // Números de outros países são mostrados como estão.
  if (!digitos.startsWith('55') || digitos.length < 12) return e164;
  return _mascarar(digitos.substring(2));
}

/// Aplica a máscara brasileira a uma sequência de dígitos (já sem o 55).
String _mascarar(String digitos) {
  if (digitos.isEmpty) return '';
  if (digitos.length <= 2) return '($digitos';

  final ddd = digitos.substring(0, 2);
  final numero = digitos.substring(2);

  // Celular (9 dígitos) quebra depois do 5º; fixo (8 dígitos), depois do 4º.
  final corte = numero.length > 8 ? 5 : 4;
  if (numero.length <= corte) return '($ddd) $numero';
  return '($ddd) ${numero.substring(0, corte)}-${numero.substring(corte)}';
}

/// Formata o telefone enquanto a pessoa digita, mantendo o cursor no lugar
/// certo: dá para corrigir um número no meio sem o texto pular para o fim.
class MascaraTelefone extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue anterior,
    TextEditingValue novo,
  ) {
    final fim = novo.text.length;
    final cursor = novo.selection.isValid
        ? novo.selection.extentOffset.clamp(0, fim)
        : fim;

    var digitos = apenasDigitos(novo.text);
    var antesDoCursor = apenasDigitos(novo.text.substring(0, cursor)).length;

    // Apagou só um símbolo da máscara ("(", ")", "-" ou espaço): apaga
    // também o número antes dele. Sem isso, a máscara devolveria o símbolo
    // e o Backspace pareceria não funcionar.
    final apagouSimbolo =
        novo.text.length < anterior.text.length &&
        digitos == apenasDigitos(anterior.text);
    if (apagouSimbolo && antesDoCursor > 0) {
      digitos =
          digitos.substring(0, antesDoCursor - 1) +
          digitos.substring(antesDoCursor);
      antesDoCursor--;
    }

    if (digitos.length > 11 && digitos.startsWith('55')) {
      digitos = digitos.substring(2);
      antesDoCursor = antesDoCursor > 2 ? antesDoCursor - 2 : 0;
    }
    if (digitos.length > 11) digitos = digitos.substring(0, 11);
    if (antesDoCursor > digitos.length) antesDoCursor = digitos.length;

    final texto = _mascarar(digitos);
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(
        offset: _posicaoDepoisDoDigito(texto, antesDoCursor),
      ),
    );
  }
}

/// Onde o cursor fica depois do n-ésimo dígito do texto mascarado. Se
/// logo depois vierem símbolos da máscara e mais números, o cursor pula
/// os símbolos e fica colado no próximo número.
int _posicaoDepoisDoDigito(String texto, int n) {
  final numero = RegExp(r'\d');
  var posicao = 0;
  var contados = 0;
  while (contados < n && posicao < texto.length) {
    if (numero.hasMatch(texto[posicao])) contados++;
    posicao++;
  }
  var proximo = posicao;
  while (proximo < texto.length && !numero.hasMatch(texto[proximo])) {
    proximo++;
  }
  return proximo < texto.length ? proximo : posicao;
}
