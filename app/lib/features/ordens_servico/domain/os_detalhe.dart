import 'assinatura_os.dart';
import 'status_os.dart';

/// Um serviço ou peça da OS.
class ItemOs {
  const ItemOs({
    required this.id,
    required this.tipo,
    required this.descricao,
    required this.quantidade,
    required this.valorUnitario,
    this.trazidaPeloCliente = false,
  });

  factory ItemOs.deJson(Map<String, dynamic> json) => ItemOs(
    id: json['id'] as String,
    tipo: json['tipo'] as String,
    descricao: json['descricao'] as String,
    quantidade: (json['quantidade'] as num).toDouble(),
    valorUnitario: (json['valor_unitario'] as num).toDouble(),
    trazidaPeloCliente: json['trazida_pelo_cliente'] as bool? ?? false,
  );

  final String id;

  /// "servico" ou "peca".
  final String tipo;
  final String descricao;
  final double quantidade;
  final double valorUnitario;

  /// Peça que o cliente trouxe: aparece na OS, mas não é cobrada.
  final bool trazidaPeloCliente;

  /// Valor do item (quantidade x valor unitário), cobrado ou não.
  double get total => quantidade * valorUnitario;

  /// O que entra na soma da OS: zero se a peça é do cliente.
  double get valorCobrado => trazidaPeloCliente ? 0 : total;
}

/// Uma mudança de status no histórico da OS.
class RegistroHistorico {
  const RegistroHistorico({
    required this.statusNovo,
    required this.alteradoEm,
    this.statusAnterior,
    this.observacao,
    this.alteradoPorNome,
  });

  factory RegistroHistorico.deJson(Map<String, dynamic> json) =>
      RegistroHistorico(
        statusAnterior: json['status_anterior'] == null
            ? null
            : StatusOs.doBanco(json['status_anterior'] as String),
        statusNovo: StatusOs.doBanco(json['status_novo'] as String),
        observacao: json['observacao'] as String?,
        alteradoEm: DateTime.parse(json['alterado_em'] as String),
        alteradoPorNome: json['alterado_por_nome'] as String?,
      );

  /// `null` no registro da criação da OS.
  final StatusOs? statusAnterior;
  final StatusOs statusNovo;
  final String? observacao;
  final DateTime alteradoEm;
  final String? alteradoPorNome;
}

/// O cliente, como aparece no detalhe da OS.
class ClienteDaOs {
  const ClienteDaOs({
    required this.id,
    required this.nome,
    this.telefone,
    this.email,
    this.quantidadeOs = 0,
    this.termoNome,
    this.termoAssinatura,
    this.termoAssinadoEm,
  });

  factory ClienteDaOs.deJson(Map<String, dynamic> json) => ClienteDaOs(
    id: json['id'] as String,
    nome: json['nome'] as String,
    telefone: json['telefone'] as String?,
    email: json['email'] as String?,
    quantidadeOs: (json['quantidade_os'] as num?)?.toInt() ?? 0,
    termoNome: json['termo_nome'] as String?,
    termoAssinatura: json['termo_assinatura'] as String?,
    termoAssinadoEm: json['termo_assinado_em'] == null
        ? null
        : DateTime.parse(json['termo_assinado_em'] as String),
  );

  final String id;
  final String nome;
  final String? telefone;
  final String? email;
  final int quantidadeOs;

  /// O termo de responsabilidade: quem assinou, o desenho e quando.
  final String? termoNome;
  final String? termoAssinatura;
  final DateTime? termoAssinadoEm;

  bool get temTermo => termoAssinadoEm != null;
}

/// A OS completa, como vem da função `detalhe_os`.
class OsDetalhe {
  const OsDetalhe({
    required this.id,
    required this.numero,
    required this.status,
    required this.equipamento,
    required this.descricaoProblema,
    required this.criadoEm,
    required this.cliente,
    this.diagnostico,
    this.acessorios,
    this.numeroSerie,
    this.estadoEntrada,
    this.servicoRealizado,
    this.desconto = 0,
    this.descontoPercentual,
    this.temGarantia = true,
    this.estimativaInicial,
    this.estimativaSubstituidaEm,
    this.valorTotal = 0,
    this.previsaoEntrega,
    this.origem = 'manual',
    this.entregueEm,
    this.criadoPorNome,
    this.itens = const [],
    this.historico = const [],
    this.assinaturas = const [],
  });

  factory OsDetalhe.deJson(Map<String, dynamic> json) => OsDetalhe(
    id: json['id'] as String,
    numero: (json['numero'] as num).toInt(),
    status: StatusOs.doBanco(json['status'] as String),
    equipamento: json['equipamento'] as String,
    descricaoProblema: json['descricao_problema'] as String,
    diagnostico: json['diagnostico'] as String?,
    acessorios: json['acessorios'] as String?,
    numeroSerie: json['numero_serie'] as String?,
    estadoEntrada: json['estado_entrada'] as String?,
    servicoRealizado: json['servico_realizado'] as String?,
    desconto: (json['desconto'] as num?)?.toDouble() ?? 0,
    descontoPercentual: (json['desconto_percentual'] as num?)?.toDouble(),
    temGarantia: json['tem_garantia'] as bool? ?? true,
    estimativaInicial: (json['estimativa_inicial'] as num?)?.toDouble(),
    estimativaSubstituidaEm: json['estimativa_substituida_em'] == null
        ? null
        : DateTime.parse(json['estimativa_substituida_em'] as String),
    valorTotal: (json['valor_total'] as num?)?.toDouble() ?? 0,
    previsaoEntrega: json['previsao_entrega'] == null
        ? null
        : DateTime.parse(json['previsao_entrega'] as String),
    origem: json['origem'] as String? ?? 'manual',
    criadoEm: DateTime.parse(json['criado_em'] as String),
    entregueEm: json['entregue_em'] == null
        ? null
        : DateTime.parse(json['entregue_em'] as String),
    criadoPorNome: json['criado_por_nome'] as String?,
    cliente: ClienteDaOs.deJson(json['cliente'] as Map<String, dynamic>),
    itens: [
      for (final item in json['itens'] as List<dynamic>)
        ItemOs.deJson(item as Map<String, dynamic>),
    ],
    historico: [
      for (final registro in json['historico'] as List<dynamic>)
        RegistroHistorico.deJson(registro as Map<String, dynamic>),
    ],
    assinaturas: [
      for (final assinatura
          in json['assinaturas'] as List<dynamic>? ?? const [])
        AssinaturaOs.deJson(assinatura as Map<String, dynamic>),
    ],
  );

  final String id;
  final int numero;
  final StatusOs status;
  final String equipamento;
  final String descricaoProblema;
  final String? diagnostico;
  final String? acessorios;

  /// Número de série ou IMEI.
  final String? numeroSerie;

  /// Como o aparelho chegou: riscos, trincas, o que já não funcionava.
  final String? estadoEntrada;

  /// O que foi feito no aparelho, para o laudo de entrega.
  final String? servicoRealizado;

  final double desconto;

  /// Desconto em porcentagem, ou `null` quando o desconto é em reais.
  final double? descontoPercentual;

  /// Se a OS tem garantia: com garantia, os termos saem no PDF.
  final bool temGarantia;

  /// Valor do "Orçamento inicial" que saiu da OS quando entrou o primeiro
  /// item de verdade, ou `null` se isso não aconteceu.
  final double? estimativaInicial;

  /// Quando a estimativa foi substituída pelos itens.
  final DateTime? estimativaSubstituidaEm;

  final double valorTotal;
  final DateTime? previsaoEntrega;

  /// "manual" ou "audio".
  final String origem;
  final DateTime criadoEm;
  final DateTime? entregueEm;
  final String? criadoPorNome;
  final ClienteDaOs cliente;
  final List<ItemOs> itens;
  final List<RegistroHistorico> historico;

  /// Assinaturas e respostas do cliente, da mais antiga para a mais nova.
  final List<AssinaturaOs> assinaturas;

  /// Soma dos itens, antes do desconto.
  double get subtotal =>
      itens.fold<double>(0, (soma, item) => soma + item.valorCobrado);
}
