import '../../../core/formatting/datas.dart';
import '../../../core/formatting/moeda.dart';
import '../../link_cliente/domain/link_cliente.dart';
import 'assinatura_os.dart';
import 'formatos_os.dart';
import 'mensagem_os.dart';
import 'os_detalhe.dart';
import 'status_os.dart';

bool _encerrada(OsDetalhe os) =>
    os.status == StatusOs.entregue || os.status == StatusOs.cancelada;

bool _prontaOuEntregue(OsDetalhe os) =>
    os.status == StatusOs.pronta || os.status == StatusOs.entregue;

bool _antesDoServico(OsDetalhe os) =>
    os.status == StatusOs.aberta ||
    os.status == StatusOs.emAnalise ||
    os.status == StatusOs.aguardandoAprovacao;

/// Se o cliente já assinou esse momento. Na aprovação, só conta se aprovou:
/// depois de uma recusa, o orçamento pode ser enviado de novo.
bool jaAssinou(OsDetalhe os, MomentoAssinatura momento) => os.assinaturas.any(
  (a) =>
      a.momento == momento &&
      (momento != MomentoAssinatura.aprovacao || a.aprovado == true),
);

/// Se a entrada do aparelho ainda precisa ser confirmada. Com o termo de
/// responsabilidade assinado, não: o termo já confirma o que foi registrado
/// na chegada de cada OS (aparelho, defeito, estado e acessórios).
bool _faltaEntrada(OsDetalhe os) =>
    !os.cliente.temTermo &&
    !_encerrada(os) &&
    !_prontaOuEntregue(os) &&
    !jaAssinou(os, MomentoAssinatura.entrada);

/// O que ainda dá para pedir ao cliente pelo link, conforme o status da OS.
List<FinalidadeLink> finalidadesDoLink(OsDetalhe os) => [
  if (_antesDoServico(os) &&
      os.itens.isNotEmpty &&
      !jaAssinou(os, MomentoAssinatura.aprovacao))
    FinalidadeLink.aprovarOrcamento,
  if (_faltaEntrada(os)) FinalidadeLink.assinarEntrada,
  if (_prontaOuEntregue(os) && !jaAssinou(os, MomentoAssinatura.entrega))
    FinalidadeLink.assinarEntrega,
];

/// O que o cliente ainda pode assinar no balcão, na tela da loja.
List<MomentoAssinatura> momentosNoBalcao(OsDetalhe os) => [
  if (_faltaEntrada(os)) MomentoAssinatura.entrada,
  if (_prontaOuEntregue(os) && !jaAssinou(os, MomentoAssinatura.entrega))
    MomentoAssinatura.entrega,
];

/// O que dá para pedir na mensagem com link. A retirada fica de fora: ela é
/// confirmada na loja, com o cliente presente (ver [retiradaPendente]).
List<FinalidadeLink> finalidadesDaMensagem(OsDetalhe os) => [
  for (final finalidade in finalidadesDoLink(os))
    if (finalidade != FinalidadeLink.assinarEntrega) finalidade,
];

/// Se o aparelho está pronto ou entregue e a retirada ainda não foi
/// confirmada pelo cliente.
bool retiradaPendente(OsDetalhe os) =>
    momentosNoBalcao(os).contains(MomentoAssinatura.entrega);

/// O que o cliente declara ao confirmar a retirada na tela da loja.
String textoRetirada(OsDetalhe os, {required DateTime data}) =>
    'Eu, ${os.cliente.nome}, declaro que retirei nesta data '
    '(${dataHoraCompleta(data)}) o equipamento ${os.equipamento}, referente '
    'à OS ${formatarNumeroOs(os.numero)}, e que ele foi conferido na minha '
    'presença.';

String tituloFinalidade(FinalidadeLink finalidade) => switch (finalidade) {
  FinalidadeLink.aprovarOrcamento => 'Aprovar o orçamento',
  FinalidadeLink.assinarEntrada => 'Assinar a entrada do aparelho',
  FinalidadeLink.assinarEntrega => 'Assinar a entrega do aparelho',
};

/// A mensagem do WhatsApp que leva o link ao cliente.
String mensagemLinkCliente(
  OsDetalhe os, {
  required FinalidadeLink finalidade,
  required String link,
  required DateTime expiraEm,
  required String empresa,
}) {
  final numero = formatarNumeroOs(os.numero);
  final equipamento = 'seu equipamento (${os.equipamento})';
  final pedido = switch (finalidade) {
    FinalidadeLink.aprovarOrcamento =>
      'O orçamento do $equipamento ficou pronto (OS $numero): '
          '${formatarMoeda(os.valorTotal)}. Veja os itens e responda por '
          'este link:',
    FinalidadeLink.assinarEntrada =>
      'Para confirmar a entrada do $equipamento (OS $numero), assine por '
          'este link:',
    FinalidadeLink.assinarEntrega =>
      'Para confirmar a retirada do $equipamento (OS $numero), abra '
          'este link aqui na loja:',
  };

  return [
    'Olá, ${primeiroNome(os.cliente.nome)}!',
    '',
    pedido,
    link,
    '',
    'O link vale até ${dataHoraCompleta(expiraEm)} e só pode ser usado '
        'uma vez.',
    '',
    empresa,
  ].join('\n');
}
