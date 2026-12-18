import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/ambiente.dart';
import '../../../core/formatting/datas.dart';
import '../../../core/formatting/telefone.dart';
import '../../../core/router/rotas.dart';
import '../../link_cliente/domain/link_cliente.dart';
import '../data/assinaturas_repository.dart';
import '../domain/falha_os.dart';
import '../domain/mensagem_os.dart';
import '../domain/os_detalhe.dart';
import '../domain/regras_assinatura.dart';
import '../domain/status_os.dart';
import 'widgets/dialogo_texto.dart';

enum _OpcaoEnvio { whatsapp, link, pdf }

/// O botão "Enviar OS": pergunta como enviar e segue com a opção escolhida.
Future<void> enviarOs(
  BuildContext context, {
  required OsDetalhe os,
  required String empresa,
}) async {
  final telefone = os.cliente.telefone;
  final finalidades = finalidadesDaMensagem(os);
  final opcao = await _escolherOpcao(
    context,
    temTelefone: telefone != null,
    finalidades: finalidades,
    legendaDoLink: legendaDoLink(os),
  );
  if (opcao == null || !context.mounted) return;

  switch (opcao) {
    case _OpcaoEnvio.pdf:
      context.push(Rotas.pdfOs(os.id));
    case _OpcaoEnvio.link:
      final finalidade = finalidades.length == 1
          ? finalidades.single
          : await _escolherFinalidade(context, finalidades);
      if (finalidade == null || !context.mounted) return;
      await enviarLinkCliente(
        context,
        os: os,
        empresa: empresa,
        finalidade: finalidade,
      );
    case _OpcaoEnvio.whatsapp:
      final texto = await pedirTexto(
        context,
        titulo: 'Mensagem para ${primeiroNome(os.cliente.nome)}',
        rotulo: 'Mensagem',
        ajuda: 'Você pode ajustar o texto antes de enviar.',
        inicial: mensagemWhatsApp(os, empresa: empresa),
        obrigatorio: true,
        minLinhas: 6,
        maximoCaracteres: 1000,
        textoConfirmar: 'Abrir WhatsApp',
      );
      if (texto == null || telefone == null || !context.mounted) return;
      await _abrirWhatsApp(ScaffoldMessenger.of(context), telefone, texto);
  }
}

/// O que a opção "Mensagem com link para o cliente" faz nesta OS.
String legendaDoLink(OsDetalhe os) {
  final finalidades = finalidadesDaMensagem(os);
  final aprovar = finalidades.contains(FinalidadeLink.aprovarOrcamento);
  final entrada = finalidades.contains(FinalidadeLink.assinarEntrada);
  if (aprovar && entrada) {
    return 'O cliente aprova o orçamento ou confirma a entrada pelo celular';
  }
  if (aprovar) {
    return 'O cliente vê o orçamento e aprova ou recusa pelo celular';
  }
  if (entrada) return 'O cliente confirma pelo celular a entrada do aparelho';
  if (os.status == StatusOs.pronta || os.status == StatusOs.entregue) {
    return 'A retirada é confirmada na loja, com o cliente presente';
  }
  return 'Nada para o cliente confirmar nesta OS';
}

/// Cria o link de uso único e manda pelo WhatsApp. Sem telefone
/// cadastrado, copia o link para colar onde quiser. Também é usado na
/// retirada, quando o cliente confirma no próprio celular, na loja.
Future<void> enviarLinkCliente(
  BuildContext context, {
  required OsDetalhe os,
  required String empresa,
  required FinalidadeLink finalidade,
}) async {
  final mensagens = ScaffoldMessenger.of(context);
  final LinkCriado link;
  try {
    link = await ProviderScope.containerOf(
      context,
      listen: false,
    ).read(assinaturasRepositoryProvider).criarLink(os.id, finalidade);
  } on FalhaOs catch (falha) {
    mensagens.showSnackBar(SnackBar(content: Text(falha.mensagem)));
    return;
  }
  if (!context.mounted) return;

  final endereco = link.endereco(Ambiente.origemDosLinks);
  final telefone = os.cliente.telefone;
  if (telefone == null) {
    // O aviso vem antes: copiar pode demorar a responder em alguns aparelhos.
    mensagens.showSnackBar(
      const SnackBar(
        content: Text('Link copiado. Cole na conversa com o cliente.'),
      ),
    );
    await Clipboard.setData(ClipboardData(text: endereco));
    return;
  }

  final texto = await pedirTexto(
    context,
    titulo: 'Link para ${primeiroNome(os.cliente.nome)}',
    rotulo: 'Mensagem',
    ajuda:
        'O link vale até ${dataHoraCompleta(link.expiraEm)} e só pode ser '
        'usado uma vez.',
    inicial: mensagemLinkCliente(
      os,
      finalidade: finalidade,
      link: endereco,
      expiraEm: link.expiraEm,
      empresa: empresa,
    ),
    obrigatorio: true,
    minLinhas: 6,
    maximoCaracteres: 1000,
    textoConfirmar: 'Abrir WhatsApp',
  );
  if (texto == null) return;
  await _abrirWhatsApp(mensagens, telefone, texto);
}

Future<void> _abrirWhatsApp(
  ScaffoldMessengerState mensagens,
  String telefone,
  String texto,
) async {
  final endereco = Uri.parse(
    'https://wa.me/${apenasDigitos(telefone)}'
    '?text=${Uri.encodeComponent(texto)}',
  );
  final abriu = await launchUrl(endereco, mode: LaunchMode.externalApplication);
  if (!abriu) {
    mensagens.showSnackBar(
      const SnackBar(content: Text('Não foi possível abrir o WhatsApp.')),
    );
  }
}

Future<_OpcaoEnvio?> _escolherOpcao(
  BuildContext context, {
  required bool temTelefone,
  required List<FinalidadeLink> finalidades,
  required String legendaDoLink,
}) {
  return showModalBottomSheet<_OpcaoEnvio>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final tema = Theme.of(context);

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text('Enviar OS', style: tema.textTheme.titleLarge),
              ),
              ListTile(
                leading: const Icon(Icons.chat_outlined),
                title: const Text('Mensagem no WhatsApp'),
                subtitle: Text(
                  temTelefone
                      ? 'Texto pronto de acordo com o status da OS'
                      : 'O cliente não tem telefone cadastrado',
                ),
                enabled: temTelefone,
                onTap: () => Navigator.of(context).pop(_OpcaoEnvio.whatsapp),
              ),
              ListTile(
                leading: const Icon(Icons.link_rounded),
                title: const Text('Mensagem com link para o cliente'),
                subtitle: Text(legendaDoLink),
                enabled: finalidades.isNotEmpty,
                onTap: () => Navigator.of(context).pop(_OpcaoEnvio.link),
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: const Text('PDF da OS'),
                subtitle: const Text('Ver, imprimir ou compartilhar'),
                onTap: () => Navigator.of(context).pop(_OpcaoEnvio.pdf),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}

/// Quando há mais de uma coisa para o cliente fazer, pergunta qual.
Future<FinalidadeLink?> _escolherFinalidade(
  BuildContext context,
  List<FinalidadeLink> finalidades,
) {
  return showModalBottomSheet<FinalidadeLink>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final tema = Theme.of(context);

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  'O que o cliente vai fazer?',
                  style: tema.textTheme.titleLarge,
                ),
              ),
              for (final finalidade in finalidades)
                ListTile(
                  leading: Icon(
                    finalidade == FinalidadeLink.aprovarOrcamento
                        ? Icons.request_quote_outlined
                        : Icons.draw_outlined,
                  ),
                  title: Text(tituloFinalidade(finalidade)),
                  onTap: () => Navigator.of(context).pop(finalidade),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}
