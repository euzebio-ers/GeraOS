import '../domain/os_detalhe.dart';
import '../domain/status_os.dart';

/// Qual documento o PDF da OS é, conforme a etapa em que ela está.
enum TipoDocumentoOs {
  /// A OS ainda está em aberto: o cliente confere o que deixou na
  /// assistência e como o aparelho chegou.
  comprovanteEntrada(
    titulo: 'Comprovante de entrada',
    secaoAtendimento: 'Atendimento',
    secaoValores: 'Orçamento',
    prefixoArquivo: 'Comprovante',
    declaracao:
        'Declaro que deixei o aparelho descrito acima para análise, '
        'no estado e com os acessórios informados neste comprovante.',
  ),

  /// O serviço terminou: o laudo acompanha o aparelho na entrega.
  laudoEntrega(
    titulo: 'Laudo técnico e entrega',
    secaoAtendimento: 'Laudo técnico',
    secaoValores: 'Peças e serviços',
    prefixoArquivo: 'Laudo',
    declaracao:
        'Declaro que recebi o aparelho descrito acima com os acessórios '
        'deixados e que fui informado do serviço realizado.',
  ),

  /// A OS foi cancelada: o aparelho volta para o cliente.
  cancelada(
    titulo: 'Ordem de serviço cancelada',
    secaoAtendimento: 'Atendimento',
    secaoValores: 'Orçamento',
    prefixoArquivo: 'OS',
    declaracao:
        'Declaro que recebi de volta o aparelho descrito acima com os '
        'acessórios deixados.',
  );

  const TipoDocumentoOs({
    required this.titulo,
    required this.secaoAtendimento,
    required this.secaoValores,
    required this.prefixoArquivo,
    required this.declaracao,
  });

  /// O nome do documento, no topo do PDF.
  final String titulo;

  /// Título da seção com o defeito, o diagnóstico e o serviço.
  final String secaoAtendimento;

  /// Título da seção com os itens e o total.
  final String secaoValores;

  /// Início do nome do arquivo: "Laudo-0127.pdf".
  final String prefixoArquivo;

  /// O texto que o cliente assina.
  final String declaracao;

  /// Pronta para retirar ou já entregue: o serviço terminou, sai o laudo.
  static TipoDocumentoOs daOs(OsDetalhe os) => switch (os.status) {
    StatusOs.pronta || StatusOs.entregue => laudoEntrega,
    StatusOs.cancelada => cancelada,
    _ => comprovanteEntrada,
  };

  /// "Comprovante-0127.pdf", "Laudo-0127.pdf".
  String nomeArquivo(int numero) =>
      '$prefixoArquivo-${numero.toString().padLeft(4, '0')}.pdf';
}
