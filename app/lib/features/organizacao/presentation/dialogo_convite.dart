import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/ambiente.dart';
import '../../../core/formatting/datas.dart';
import '../../../core/widgets/codigo_qr.dart';
import '../domain/equipe.dart';

/// A mensagem pronta para mandar ao técnico pelo WhatsApp.
String mensagemConvite({
  required String nomeEmpresa,
  required String link,
  required DateTime expiraEm,
}) =>
    'Olá! Você foi convidado para a equipe da $nomeEmpresa no GeraOS. '
    'Toque no link para entrar:\n$link\n\n'
    'O convite vale até ${dataHoraCompleta(expiraEm)} '
    'e só pode ser usado uma vez.';

/// Mostra o QR code e o link de um convite recém-criado.
Future<void> mostrarConvite(
  BuildContext context, {
  required ConviteCriado convite,
  required String nomeEmpresa,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) =>
        _DialogoConvite(convite: convite, nomeEmpresa: nomeEmpresa),
  );
}

class _DialogoConvite extends StatelessWidget {
  const _DialogoConvite({required this.convite, required this.nomeEmpresa});

  final ConviteCriado convite;
  final String nomeEmpresa;

  Future<void> _copiar(BuildContext context, String link) async {
    final mensagens = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: link));
    mensagens.showSnackBar(const SnackBar(content: Text('Link copiado.')));
  }

  Future<void> _enviarWhatsApp(BuildContext context, String link) async {
    final mensagens = ScaffoldMessenger.of(context);
    final texto = mensagemConvite(
      nomeEmpresa: nomeEmpresa,
      link: link,
      expiraEm: convite.expiraEm,
    );
    final abriu = await launchUrl(
      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(texto)}'),
      mode: LaunchMode.externalApplication,
    );
    if (!abriu) {
      mensagens.showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o WhatsApp.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final link = convite.link(Ambiente.origemDosLinks);

    return AlertDialog(
      title: const Text('Convite criado'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CodigoQr(dados: link),
            const SizedBox(height: 16),
            Text(
              'Peça para o técnico apontar a câmera do celular para o código, '
              'ou envie o link para ele.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            SelectableText(
              link,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              'Vale até ${dataHoraCompleta(convite.expiraEm)}, para uma pessoa. '
              'O código só aparece agora: se fechar, crie outro convite.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => _copiar(context, link),
          icon: const Icon(Icons.copy_rounded),
          label: const Text('Copiar link'),
        ),
        TextButton.icon(
          onPressed: () => _enviarWhatsApp(context, link),
          icon: const Icon(Icons.chat_outlined),
          label: const Text('WhatsApp'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Pronto'),
        ),
      ],
    );
  }
}
