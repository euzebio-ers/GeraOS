import '../../../core/formatting/datas.dart';
import '../../../core/formatting/documento.dart';
import '../../../core/formatting/telefone.dart';
import '../../organizacao/domain/dados_empresa.dart';

/// Versão do texto do termo. Mude a cada alteração no texto: o banco guarda
/// qual versão cada cliente assinou, com o texto e o hash dele.
const versaoTermo = 1;

/// O termo de responsabilidade que o cliente assina uma vez, no balcão.
/// Com ele, as aprovações e confirmações pelo link não pedem assinatura.
String textoTermo({
  required DadosEmpresa empresa,
  required String cliente,
  String? telefone,
  required DateTime data,
}) {
  final loja = empresa.nome;
  final dadosLoja = [
    loja,
    if (empresa.documento != null) documentoComRotulo(empresa.documento!),
    if (empresa.endereco != null) empresa.endereco!,
    if (empresa.telefone != null) formatarTelefone(empresa.telefone!),
  ].join(' · ');
  final contato = telefone == null
      ? 'o telefone cadastrado'
      : 'o WhatsApp ou telefone ${formatarTelefone(telefone)}';

  return [
    'TERMO DE RESPONSABILIDADE E DE ACEITE ELETRÔNICO',
    dadosLoja,
    'Cliente: $cliente',
    '1. Entrega do aparelho para análise\n'
        'Deixo meu aparelho em $loja para diagnóstico e, se eu aprovar, '
        'para conserto. Confirmo que as informações registradas na ordem de '
        'serviço de cada atendimento (aparelho, número de série ou IMEI, '
        'defeito relatado, estado na chegada e acessórios deixados) '
        'correspondem ao que entreguei. Defeitos, riscos e marcas registrados '
        'na chegada já existiam antes do atendimento e não são de '
        'responsabilidade da assistência.',
    '2. Meus dados no aparelho\n'
        'Sou responsável por fazer cópia (backup) das minhas fotos, contatos '
        'e demais arquivos antes de deixar o aparelho. A assistência toma os '
        'cuidados necessários, mas alguns reparos podem exigir apagar ou '
        'restaurar o sistema.',
    '3. Orçamento e aprovação\n'
        'O serviço só é feito depois que eu aprovar o orçamento, com as '
        'peças, os serviços e o valor total discriminados. Se eu recusar, o '
        'aparelho me é devolvido sem custo.',
    '4. Aprovações e confirmações pelo link\n'
        'Concordo que as próximas aprovações de orçamento e confirmações de '
        'entrada e de retirada do aparelho possam ser feitas por um link de '
        'uso único enviado para $contato, sem precisar assinar de novo. Ao '
        'tocar em "Aprovar" ou "Confirmar" nesse link, depois de marcar que '
        'li e concordo, manifesto minha concordância com o documento mostrado '
        'na tela. O sistema registra a data, a hora, o endereço de internet '
        '(IP), o aparelho usado e uma cópia do documento que eu vi. Cada link '
        'vale por tempo limitado e só pode ser usado uma vez. Devo manter meu '
        'celular protegido e avisar a assistência se trocar de número.',
    '5. Uso da minha assinatura\n'
        'A assinatura que faço neste termo fica guardada pela assistência e '
        'aparece nos comprovantes e laudos dos meus atendimentos, identificada '
        'como a assinatura deste termo e com a data em que foi feita. Ela não '
        'é usada para nenhum outro fim.',
    '6. Retirada do aparelho\n'
        'Serei avisado quando o aparelho estiver pronto ou quando eu recusar o '
        'orçamento. Devo retirá-lo em até 15 dias após o aviso.',
    '7. Garantia\n'
        'A garantia de cada serviço segue os termos que aparecem no laudo de '
        'entrega daquele atendimento.',
    '8. Meus dados pessoais\n'
        'Meu nome, telefone e demais dados são usados só para o meu '
        'atendimento e para os avisos sobre o meu aparelho, de acordo com a '
        'Lei Geral de Proteção de Dados (LGPD). Posso pedir a correção ou a '
        'exclusão dos meus dados a qualquer momento, respeitado o que a lei '
        'obriga a assistência a guardar.',
    '9. Validade\n'
        'Este termo vale para este e para os próximos atendimentos em $loja, '
        'até que eu peça o cancelamento no balcão. Se eu cancelar o aceite '
        'pelo link, as próximas aprovações passam a ser assinadas no balcão.',
    'Declaro que li e concordo com este termo. ${dataCompleta(data)}.',
  ].join('\n\n');
}
