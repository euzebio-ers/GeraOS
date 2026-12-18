import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/ambiente.dart';
import '../../../core/formatting/telefone.dart';
import '../../../core/router/rotas.dart';
import '../../link_cliente/domain/link_cliente.dart';
import '../../organizacao/data/estado_organizacao.dart';
import '../../organizacao/data/minha_assinatura_repository.dart';
import '../../organizacao/data/organizacao_repository.dart';
import '../../organizacao/domain/dados_empresa.dart';
import '../data/assinaturas_repository.dart';
import '../domain/falha_os.dart';
import '../domain/mensagem_os.dart';
import '../domain/os_detalhe.dart';
import '../domain/regras_assinatura.dart';
import '../pdf/compartilhar_pdf.dart';
import '../pdf/gerar_pdf_os.dart';
import '../pdf/tipo_documento_os.dart';
import 'widgets/dialogo_texto.dart';

enum _OpcaoEnvio { whatsapp, whatsappComPdf, link, pdf }

/// O botão "Enviar OS": pergunta como enviar e segue com a opção escolhida.
Future<void> enviarOs(
  BuildContext context, {
  required OsDetalhe os,
  required String empresa,
}) async {
  final telefone = os.cliente.telefone;
  final finalidades = finalidadesDoLink(os);
  final opcao = await _escolherOpcao(
    context,
    temTelefone: telefone != null,
    podeEnviarLink: finalidades.isNotEmpty,
  );
  if (opcao == null || !context.mounted) return;

  switch (opcao) {
    case _OpcaoEnvio.pdf:
      context.push(Rotas.pdfOs(os.id));
    case _OpcaoEnvio.whatsappComPdf:
      await _enviarComPdf(context, os: os, empresa: empresa);
    case _OpcaoEnvio.link:
      await _enviarLink(
        context,
        os: os,
        empresa: empresa,
        finalidades: finalidades,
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

/// A mensagem e o PDF juntos: abre a lista de compartilhamento do aparelho,
/// onde a pessoa escolhe o WhatsApp. Sem essa lista (no computador), baixa
/// o PDF e abre a conversa com a mensagem, para anexar o arquivo.
Future<void> _enviarComPdf(
  BuildContext context, {
  required OsDetalhe os,
  required String empresa,
}) async {
  final telefone = os.cliente.telefone;
  final texto = await pedirTexto(
    context,
    titulo: 'Mensagem para ${primeiroNome(os.cliente.nome)}',
    rotulo: 'Mensagem',
    ajuda: 'O PDF vai junto. Na lista que abrir, escolha o WhatsApp.',
    inicial: mensagemWhatsApp(os, empresa: empresa),
    obrigatorio: true,
    minLinhas: 6,
    maximoCaracteres: 1000,
    textoConfirmar: 'Enviar com o PDF',
  );
  if (texto == null || !context.mounted) return;

  final mensagens = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final Uint8List bytes;
  try {
    bytes = await _gerarPdf(container, os, empresa: empresa);
  } on Exception {
    mensagens.showSnackBar(
      const SnackBar(
        content: Text('Não foi possível gerar o PDF. Tente de novo.'),
      ),
    );
    return;
  }

  final compartilhou = await compartilharPdf(
    bytes,
    nomeArquivo: TipoDocumentoOs.daOs(os).nomeArquivo(os.numero),
    texto: texto,
  );
  if (compartilhou || telefone == null) return;

  mensagens.showSnackBar(
    const SnackBar(
      content: Text('O PDF foi baixado. Anexe o arquivo na conversa.'),
    ),
  );
  await _abrirWhatsApp(mensagens, telefone, texto);
}

/// O mesmo PDF da tela "PDF da OS": dados da empresa e a assinatura de
/// quem está enviando.
Future<Uint8List> _gerarPdf(
  ProviderContainer container,
  OsDetalhe os, {
  required String empresa,
}) async {
  final membro = container.read(membroAtualProvider);
  final dados = membro == null
      ? DadosEmpresa(nome: empresa)
      : await container
            .read(organizacaoRepositoryProvider)
            .buscarDadosEmpresa(membro.organizacaoId);
  final assinatura = await container
      .read(minhaAssinaturaRepositoryProvider)
      .buscar();
  return gerarPdfOs(
    os: os,
    empresa: dados,
    assinaturaEquipe: assinatura,
    nomeResponsavel: membro?.nome,
  );
}

/// Cria o link de uso único e manda pelo WhatsApp. Sem telefone
/// cadastrado, copia o link para colar onde quiser.
Future<void> _enviarLink(
  BuildContext context, {
  required OsDetalhe os,
  required String empresa,
  required List<FinalidadeLink> finalidades,
}) async {
  final finalidade = finalidades.length == 1
      ? finalidades.single
      : await _escolherFinalidade(context, finalidades);
  if (finalidade == null || !context.mounted) return;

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
    ajuda: 'O link vale por 48 horas e só pode ser usado uma vez.',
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
  required bool podeEnviarLink,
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
                leading: const Icon(Icons.attach_file_rounded),
                title: const Text('WhatsApp com o PDF'),
                subtitle: const Text('A mensagem e o PDF juntos'),
                onTap: () =>
                    Navigator.of(context).pop(_OpcaoEnvio.whatsappComPdf),
              ),
              ListTile(
                leading: const Icon(Icons.draw_outlined),
                title: const Text('Link para o cliente assinar'),
                subtitle: Text(
                  podeEnviarLink
                      ? 'Aprovar o orçamento ou assinar pelo celular'
                      : 'Não há nada para assinar nesta etapa',
                ),
                enabled: podeEnviarLink,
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

/// Quando há mais de uma coisa para assinar, pergunta qual.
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
