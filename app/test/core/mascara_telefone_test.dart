import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/formatting/telefone.dart';

/// Simula uma edição: o texto antes, o texto depois e onde ficou o cursor.
TextEditingValue editar(String antes, String depois, int cursor) =>
    MascaraTelefone().formatEditUpdate(
      TextEditingValue(
        text: antes,
        selection: TextSelection.collapsed(offset: antes.length),
      ),
      TextEditingValue(
        text: depois,
        selection: TextSelection.collapsed(offset: cursor),
      ),
    );

void main() {
  test('Apagar um número no meio não joga o cursor para o fim', () {
    final resultado = editar('(71) 99234-1180', '(71) 9234-1180', 5);

    expect(resultado.text, '(71) 9234-1180');
    expect(resultado.selection.baseOffset, 5);
  });

  test('Digitar no meio coloca o número no lugar certo', () {
    final resultado = editar('(71) 9234-1180', '(71) 99234-1180', 6);

    expect(resultado.text, '(71) 99234-1180');
    expect(resultado.selection.baseOffset, 6);
  });

  test('Apagar o traço apaga o número antes dele', () {
    final resultado = editar('(71) 99234-1180', '(71) 992341180', 10);

    expect(resultado.text, '(71) 9923-1180');
  });

  test('Digitar no fim continua com o cursor no fim', () {
    final resultado = editar('(71) 9923-4', '(71) 9923-41', 12);

    expect(resultado.text, '(71) 9923-41');
    expect(resultado.selection.baseOffset, resultado.text.length);
  });
}
