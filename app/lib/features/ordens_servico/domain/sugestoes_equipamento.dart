import '../../../core/formatting/busca.dart';
import 'modelos_comuns.dart';

/// Um aparelho sugerido no campo "Aparelho, marca e modelo".
class SugestaoEquipamento {
  const SugestaoEquipamento({
    required this.nome,
    this.usos = 0,
    this.daEmpresa = false,
  });

  /// Uma linha da função `sugestoes_equipamentos` do banco.
  factory SugestaoEquipamento.deJson(Map<String, dynamic> json) =>
      SugestaoEquipamento(
        nome: json['equipamento'] as String,
        usos: (json['usos'] as num).toInt(),
        daEmpresa: true,
      );

  final String nome;

  /// Em quantas OS da empresa esse aparelho já apareceu.
  final int usos;

  /// `true` se veio das OS da empresa, `false` se veio da lista geral.
  final bool daEmpresa;
}

class _Candidata {
  const _Candidata(this.sugestao, this.chave);

  final SugestaoEquipamento sugestao;
  final String chave;
}

class _Achado {
  const _Achado(this.sugestao, this.pontos);

  final SugestaoEquipamento sugestao;

  /// Quanto menor, melhor: 0 começa igual, 1 contém, 2 ou mais é parecido.
  final int pontos;
}

/// As sugestões para o que a pessoa digitou: os aparelhos da empresa
/// primeiro, depois os da lista geral, sem repetir o mesmo nome.
List<SugestaoEquipamento> sugerirEquipamentos(
  String digitado,
  List<SugestaoEquipamento> daEmpresa, {
  List<String> gerais = modelosComuns,
  int limite = 6,
}) {
  final termo = chaveDeAparelho(digitado);
  if (termo.isEmpty) return const [];

  final chavesVistas = <String>{};
  final candidatas = <_Candidata>[];
  void adicionar(SugestaoEquipamento sugestao) {
    final chave = chaveDeAparelho(sugestao.nome);
    if (chavesVistas.add(chave)) candidatas.add(_Candidata(sugestao, chave));
  }

  for (final sugestao in daEmpresa) {
    adicionar(sugestao);
  }
  for (final nome in gerais) {
    adicionar(SugestaoEquipamento(nome: nome));
  }

  final achados = <_Achado>[];
  for (final candidata in candidatas) {
    if (candidata.chave.startsWith(termo)) {
      achados.add(_Achado(candidata.sugestao, 0));
    } else if (candidata.chave.contains(termo)) {
      achados.add(_Achado(candidata.sugestao, 1));
    }
  }

  // Erro de digitação só entra quando nada combinou do jeito normal.
  if (achados.isEmpty && termo.length >= 4) {
    final maximo = termo.length >= 6 ? 2 : 1;
    for (final candidata in candidatas) {
      final distancia = distanciaParcial(termo, candidata.chave);
      if (distancia <= maximo) {
        achados.add(_Achado(candidata.sugestao, 2 + distancia));
      }
    }
  }

  // Não sugere o que já está escrito exatamente assim.
  final textoDigitado = digitado.trim();
  achados.removeWhere((achado) => achado.sugestao.nome == textoDigitado);

  achados.sort((a, b) {
    final porPontos = a.pontos.compareTo(b.pontos);
    if (porPontos != 0) return porPontos;
    if (a.sugestao.daEmpresa != b.sugestao.daEmpresa) {
      return a.sugestao.daEmpresa ? -1 : 1;
    }
    final porUso = b.sugestao.usos.compareTo(a.sugestao.usos);
    if (porUso != 0) return porUso;
    return a.sugestao.nome.compareTo(b.sugestao.nome);
  });

  return [for (final achado in achados.take(limite)) achado.sugestao];
}
