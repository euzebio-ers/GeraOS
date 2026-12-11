import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/formatting/busca.dart';

void main() {
  group('paraBusca', () {
    test('tira o acento e a maiúscula', () {
      expect(paraBusca('João'), 'joao');
      expect(paraBusca('ÂNGELA Souza'), 'angela souza');
      expect(paraBusca('Maçã'), 'maca');
    });

    test('troca todas as letras com acento', () {
      expect(
        paraBusca('àáâãäåèéêëìíîïòóôõöùúûüçñ'),
        'aaaaaaeeeeiiiiooooouuuucn',
      );
      expect(
        paraBusca('ÀÁÂÃÄÅÈÉÊËÌÍÎÏÒÓÔÕÖÙÚÛÜÇÑ'),
        'aaaaaaeeeeiiiiooooouuuucn',
      );
    });

    test('mantém números e tira só as pontas em branco', () {
      expect(paraBusca('  Moto G54 5G '), 'moto g54 5g');
    });
  });

  group('chaveDeAparelho', () {
    test('as variações do mesmo nome dão a mesma chave', () {
      final chaves = {
        chaveDeAparelho('iPhone 12'),
        chaveDeAparelho('Iphone  12'),
        chaveDeAparelho('iphone-12'),
        chaveDeAparelho('IPHONE12'),
      };
      expect(chaves, {'iphone12'});
    });

    test('modelos diferentes dão chaves diferentes', () {
      expect(chaveDeAparelho('iPhone 12'), isNot(chaveDeAparelho('iPhone 13')));
    });
  });

  group('distanciaParcial', () {
    test('é zero quando o termo aparece inteiro', () {
      expect(distanciaParcial('iphone', 'iphone12'), 0);
    });

    test('conta uma letra faltando ou trocada', () {
      expect(distanciaParcial('iphne', 'iphone12'), 1);
      expect(distanciaParcial('notbook', 'notebooklenovo'), 1);
      expect(distanciaParcial('samsumg', 'samsunggalaxy'), 1);
    });

    test('é grande quando não tem nada parecido', () {
      expect(distanciaParcial('xyzw', 'iphone12'), greaterThan(2));
    });
  });

  group('ordenarPorRelevancia', () {
    test('começa com o termo, depois palavra que começa, depois o resto', () {
      final nomes = ['Carlos Menezes', 'Maria Ana', 'Ana Lima', 'Beatriz'];

      final ordenados = ordenarPorRelevancia(nomes, 'a', (nome) => nome);

      expect(ordenados, ['Ana Lima', 'Maria Ana', 'Carlos Menezes', 'Beatriz']);
    });

    test('ignora acento e maiúscula', () {
      final ordenados = ordenarPorRelevancia(
        ['Bruno', 'Álvaro'],
        'AL',
        (nome) => nome,
      );

      expect(ordenados, ['Álvaro', 'Bruno']);
    });

    test('mantém a ordem original dentro do mesmo grupo', () {
      final ordenados = ordenarPorRelevancia(
        ['Bia', 'Bento', 'Beto'],
        'b',
        (nome) => nome,
      );

      expect(ordenados, ['Bia', 'Bento', 'Beto']);
    });
  });
}
