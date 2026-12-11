import 'dart:math' as math;

/// Ajudas para buscar ignorando maiúscula, acento e espaço.
/// O resultado de [paraBusca] deve ser igual ao de `lower(unaccent(...))`
/// do banco, porque o app compara com as colunas `nome_busca` e `busca`.

const _comAcento = 'àáâãäåèéêëìíîïòóôõöùúûüçñ';
const _semAcento = 'aaaaaaeeeeiiiiooooouuuucn';

/// "João" -> "joao", "ÂNGELA Souza" -> "angela souza".
String paraBusca(String texto) {
  final saida = StringBuffer();
  for (final letra in texto.toLowerCase().trim().split('')) {
    final posicao = _comAcento.indexOf(letra);
    saida.write(posicao == -1 ? letra : _semAcento[posicao]);
  }
  return saida.toString();
}

final _separadores = RegExp(r'[\s\-]+');

/// Chave para saber se dois nomes de aparelho são o mesmo:
/// "iPhone 12", "Iphone  12" e "iphone-12" viram "iphone12".
String chaveDeAparelho(String texto) =>
    paraBusca(texto).replaceAll(_separadores, '');

/// Menor número de erros (letra trocada, faltando ou sobrando) entre
/// [termo] e qualquer pedaço de [texto]. Zero quer dizer que o termo
/// aparece inteiro dentro do texto.
int distanciaParcial(String termo, String texto) {
  var anterior = List<int>.filled(texto.length + 1, 0);
  for (var i = 1; i <= termo.length; i++) {
    final atual = List<int>.filled(texto.length + 1, 0);
    atual[0] = i;
    for (var j = 1; j <= texto.length; j++) {
      final custo = termo[i - 1] == texto[j - 1] ? 0 : 1;
      atual[j] = math.min(
        math.min(atual[j - 1] + 1, anterior[j] + 1),
        anterior[j - 1] + custo,
      );
    }
    anterior = atual;
  }
  return anterior.reduce(math.min);
}

/// Coloca primeiro o que começa com [termo], depois o que tem alguma
/// palavra começando com ele e, por fim, o que só contém. Dentro de cada
/// grupo, a ordem original é mantida.
List<T> ordenarPorRelevancia<T>(
  Iterable<T> itens,
  String termo,
  String Function(T item) texto,
) {
  final busca = paraBusca(termo);
  final separadorDePalavras = RegExp(r'\s+');

  int pontos(T item) {
    final alvo = paraBusca(texto(item));
    if (alvo.startsWith(busca)) return 0;
    final palavras = alvo.split(separadorDePalavras);
    if (palavras.any((palavra) => palavra.startsWith(busca))) return 1;
    return 2;
  }

  var indice = 0;
  final marcados = [
    for (final item in itens)
      (indice: indice++, item: item, pontos: pontos(item)),
  ];
  marcados.sort((a, b) {
    final porPontos = a.pontos.compareTo(b.pontos);
    return porPontos != 0 ? porPontos : a.indice.compareTo(b.indice);
  });
  return [for (final marcado in marcados) marcado.item];
}
