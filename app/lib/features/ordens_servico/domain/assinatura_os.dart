/// Em que momento o cliente assinou ou respondeu.
enum MomentoAssinatura {
  entrada,
  entrega,
  aprovacao;

  static MomentoAssinatura doBanco(String valor) =>
      values.firstWhere((m) => m.name == valor, orElse: () => entrada);

  String get valorBanco => name;
}

/// Uma assinatura ou resposta do cliente, como vem no detalhe da OS.
class AssinaturaOs {
  const AssinaturaOs({
    required this.momento,
    required this.nome,
    required this.origem,
    required this.assinadoEm,
    this.aprovado,
    this.tracos,
    this.observacao,
    this.porTermo = false,
  });

  factory AssinaturaOs.deJson(Map<String, dynamic> json) => AssinaturaOs(
    momento: MomentoAssinatura.doBanco(json['momento'] as String),
    aprovado: json['aprovado'] as bool?,
    nome: json['nome'] as String,
    tracos: json['tracos'] as String?,
    observacao: json['observacao'] as String?,
    origem: json['origem'] as String,
    assinadoEm: DateTime.parse(json['assinado_em'] as String),
    porTermo: json['por_termo'] as bool? ?? false,
  );

  final MomentoAssinatura momento;

  /// Só na aprovação: se o cliente aprovou ou recusou o orçamento.
  final bool? aprovado;

  /// Nome que o cliente informou ao assinar.
  final String nome;

  /// Os traços do desenho. Na recusa do orçamento, não há assinatura.
  final String? tracos;

  /// O motivo da recusa, quando o cliente escreveu.
  final String? observacao;

  /// "balcao" ou "link".
  final String origem;
  final DateTime assinadoEm;

  /// Respondeu pelo link sem desenhar, valendo o termo de responsabilidade.
  final bool porTermo;

  bool get peloLink => origem == 'link';

  String get titulo => switch (momento) {
    MomentoAssinatura.aprovacao =>
      aprovado == true ? 'Orçamento aprovado' : 'Orçamento recusado',
    MomentoAssinatura.entrada => 'Entrada assinada',
    MomentoAssinatura.entrega => 'Entrega assinada',
  };
}
