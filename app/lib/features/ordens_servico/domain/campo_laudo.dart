import 'os_detalhe.dart';

/// Os campos do laudo que a equipe preenche na OS: como identificar o
/// aparelho, como ele chegou e o que foi feito nele.
enum CampoLaudo {
  numeroSerie(
    coluna: 'numero_serie',
    titulo: 'Número de série',
    rotulo: 'Número de série ou IMEI',
    ajuda: 'Identifica o aparelho na garantia.',
    maximoCaracteres: 40,
    mensagemSalvo: 'Número de série salvo.',
  ),
  estadoEntrada(
    coluna: 'estado_entrada',
    titulo: 'Estado na chegada',
    rotulo: 'Como o aparelho chegou',
    ajuda: 'Riscos, trincas, o que já não funcionava.',
    maximoCaracteres: 1000,
    mensagemSalvo: 'Estado na chegada salvo.',
  ),
  servicoRealizado(
    coluna: 'servico_realizado',
    titulo: 'Serviço realizado',
    rotulo: 'O que foi feito no aparelho',
    ajuda: 'Sai no laudo de entrega.',
    maximoCaracteres: 2000,
    mensagemSalvo: 'Serviço realizado salvo.',
  );

  const CampoLaudo({
    required this.coluna,
    required this.titulo,
    required this.rotulo,
    required this.ajuda,
    required this.maximoCaracteres,
    required this.mensagemSalvo,
  });

  /// Nome da coluna em `ordens_servico`.
  final String coluna;
  final String titulo;
  final String rotulo;
  final String ajuda;

  /// O mesmo limite do banco.
  final int maximoCaracteres;
  final String mensagemSalvo;

  /// O texto curto de uma linha só: os outros têm várias linhas.
  bool get umaLinha => this == numeroSerie;

  /// O valor atual do campo na OS.
  String? valorEm(OsDetalhe os) => switch (this) {
    CampoLaudo.numeroSerie => os.numeroSerie,
    CampoLaudo.estadoEntrada => os.estadoEntrada,
    CampoLaudo.servicoRealizado => os.servicoRealizado,
  };

  /// Como o texto vai para o banco: sem espaços nas pontas, `null` se
  /// ficou vazio e, no número de série, em maiúsculas.
  String? normalizar(String texto) {
    final limpo = texto.trim();
    if (limpo.isEmpty) return null;
    return this == numeroSerie ? limpo.toUpperCase() : limpo;
  }

  /// Mensagem de erro para o formulário, ou `null` se o texto serve.
  /// O campo é opcional; o número de série, se vier, tem de 3 a 40
  /// caracteres, como o banco exige.
  String? validar(String? texto) {
    final limpo = texto?.trim() ?? '';
    if (limpo.isEmpty) return null;
    if (this == numeroSerie && limpo.length < 3) {
      return 'Use pelo menos 3 caracteres.';
    }
    if (limpo.length > maximoCaracteres) {
      return 'Use no máximo $maximoCaracteres caracteres.';
    }
    return null;
  }
}
