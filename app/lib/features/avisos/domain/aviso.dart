import '../../ordens_servico/domain/assinatura_os.dart';

/// O que o cliente respondeu ou assinou pelo link, para avisar a equipe.
class Aviso {
  const Aviso({
    required this.osId,
    required this.numero,
    required this.cliente,
    required this.equipamento,
    required this.momento,
    required this.assinadoEm,
    this.aprovado,
    this.observacao,
    this.novo = false,
  });

  factory Aviso.deJson(Map<String, dynamic> json) => Aviso(
    osId: json['os_id'] as String,
    numero: (json['numero'] as num).toInt(),
    cliente: json['cliente'] as String,
    equipamento: json['equipamento'] as String,
    momento: MomentoAssinatura.doBanco(json['momento'] as String),
    aprovado: json['aprovado'] as bool?,
    observacao: json['observacao'] as String?,
    assinadoEm: DateTime.parse(json['assinado_em'] as String),
    novo: json['novo'] as bool? ?? false,
  );

  final String osId;
  final int numero;
  final String cliente;
  final String equipamento;
  final MomentoAssinatura momento;
  final DateTime assinadoEm;

  /// Só na aprovação: se o cliente aprovou ou recusou o orçamento.
  final bool? aprovado;

  /// O motivo da recusa, quando o cliente escreveu.
  final String? observacao;

  /// Chegou depois da última vez que a pessoa abriu os avisos.
  final bool novo;

  bool get recusado =>
      momento == MomentoAssinatura.aprovacao && aprovado == false;

  String get titulo => switch (momento) {
    MomentoAssinatura.aprovacao =>
      aprovado == true ? 'Orçamento aprovado' : 'Orçamento recusado',
    MomentoAssinatura.entrada => 'Entrada assinada pelo link',
    MomentoAssinatura.entrega => 'Entrega assinada pelo link',
  };

  /// O mesmo aviso, já visto.
  Aviso get comoVisto => Aviso(
    osId: osId,
    numero: numero,
    cliente: cliente,
    equipamento: equipamento,
    momento: momento,
    assinadoEm: assinadoEm,
    aprovado: aprovado,
    observacao: observacao,
  );
}
