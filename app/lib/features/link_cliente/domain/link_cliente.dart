/// O que o link de uso único pede ao cliente.
enum FinalidadeLink {
  aprovarOrcamento,
  assinarEntrada,
  assinarEntrega;

  static FinalidadeLink doBanco(String valor) => switch (valor) {
    'aprovar_orcamento' => aprovarOrcamento,
    'assinar_entrada' => assinarEntrada,
    _ => assinarEntrega,
  };

  String get valorBanco => switch (this) {
    FinalidadeLink.aprovarOrcamento => 'aprovar_orcamento',
    FinalidadeLink.assinarEntrada => 'assinar_entrada',
    FinalidadeLink.assinarEntrega => 'assinar_entrega',
  };
}

/// Se o link ainda pode ser usado.
enum SituacaoLink {
  valido,
  usado,
  cancelado,
  expirado;

  static SituacaoLink doBanco(String valor) =>
      values.firstWhere((s) => s.name == valor, orElse: () => expirado);
}

/// Um item do orçamento, como o cliente vê.
class ItemDocumento {
  const ItemDocumento({
    required this.descricao,
    required this.tipo,
    required this.quantidade,
    required this.valorUnitario,
    this.trazidaPeloCliente = false,
  });

  factory ItemDocumento.deJson(Map<String, dynamic> json) => ItemDocumento(
    descricao: json['descricao'] as String,
    tipo: json['tipo'] as String,
    quantidade: (json['quantidade'] as num).toDouble(),
    valorUnitario: (json['valor_unitario'] as num).toDouble(),
    trazidaPeloCliente: json['trazida_pelo_cliente'] as bool? ?? false,
  );

  final String descricao;

  /// "peca" ou "servico".
  final String tipo;
  final double quantidade;
  final double valorUnitario;

  /// Peça que o cliente trouxe: não entra no total.
  final bool trazidaPeloCliente;

  double get total => trazidaPeloCliente ? 0 : quantidade * valorUnitario;
}

/// A OS como o cliente vê e assina. É o mesmo conteúdo que o banco guarda
/// junto da assinatura, para provar o que foi assinado.
class DocumentoOs {
  const DocumentoOs({
    required this.numero,
    required this.cliente,
    required this.equipamento,
    required this.descricaoProblema,
    required this.valorTotal,
    this.numeroSerie,
    this.estadoEntrada,
    this.acessorios,
    this.diagnostico,
    this.servicoRealizado,
    this.temGarantia = true,
    this.desconto = 0,
    this.itens = const [],
  });

  factory DocumentoOs.deJson(Map<String, dynamic> json) => DocumentoOs(
    numero: json['numero'] as int,
    cliente: json['cliente'] as String,
    equipamento: json['equipamento'] as String,
    descricaoProblema: json['descricao_problema'] as String,
    valorTotal: (json['valor_total'] as num? ?? 0).toDouble(),
    numeroSerie: json['numero_serie'] as String?,
    estadoEntrada: json['estado_entrada'] as String?,
    acessorios: json['acessorios'] as String?,
    diagnostico: json['diagnostico'] as String?,
    servicoRealizado: json['servico_realizado'] as String?,
    temGarantia: json['tem_garantia'] as bool? ?? true,
    desconto: (json['desconto'] as num? ?? 0).toDouble(),
    itens: (json['itens'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(ItemDocumento.deJson)
        .toList(),
  );

  final int numero;
  final String cliente;
  final String equipamento;
  final String descricaoProblema;
  final double valorTotal;
  final String? numeroSerie;
  final String? estadoEntrada;
  final String? acessorios;
  final String? diagnostico;
  final String? servicoRealizado;
  final bool temGarantia;
  final double desconto;
  final List<ItemDocumento> itens;
}

/// O que o link mostra. Para link usado, cancelado ou vencido, só a
/// situação e a empresa: a OS (`documento`) vem só com o link válido.
class LinkCliente {
  const LinkCliente({
    required this.situacao,
    required this.finalidade,
    required this.expiraEm,
    required this.empresaNome,
    this.empresaTelefone,
    this.empresaDocumento,
    this.empresaEndereco,
    this.clienteTelefone,
    this.documento,
    this.temTermo = false,
    this.termoAssinadoEm,
  });

  factory LinkCliente.deJson(Map<String, dynamic> json) {
    final empresa = json['empresa'] as Map<String, dynamic>;
    final documento = json['documento'];
    return LinkCliente(
      situacao: SituacaoLink.doBanco(json['situacao'] as String),
      finalidade: FinalidadeLink.doBanco(json['finalidade'] as String),
      expiraEm: DateTime.parse(json['expira_em'] as String),
      empresaNome: empresa['nome'] as String,
      empresaTelefone: empresa['telefone'] as String?,
      empresaDocumento: empresa['documento'] as String?,
      empresaEndereco: empresa['endereco'] as String?,
      clienteTelefone: json['cliente_telefone'] as String?,
      documento: documento is Map<String, dynamic>
          ? DocumentoOs.deJson(documento)
          : null,
      temTermo: json['tem_termo'] as bool? ?? false,
      termoAssinadoEm: json['termo_assinado_em'] == null
          ? null
          : DateTime.parse(json['termo_assinado_em'] as String),
    );
  }

  final SituacaoLink situacao;
  final FinalidadeLink finalidade;
  final DateTime expiraEm;
  final String empresaNome;
  final String? empresaTelefone;

  /// CNPJ ou CPF e endereço da empresa: entram no texto do termo.
  final String? empresaDocumento;
  final String? empresaEndereco;

  /// O telefone do cliente, que o termo cita. Só vem com o link válido.
  final String? clienteTelefone;
  final DocumentoOs? documento;

  /// O cliente já assinou o termo de responsabilidade: responde sem desenhar.
  final bool temTermo;
  final DateTime? termoAssinadoEm;
}
