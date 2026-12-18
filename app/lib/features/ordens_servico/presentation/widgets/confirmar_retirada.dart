import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../link_cliente/domain/link_cliente.dart';
import '../../data/assinaturas_repository.dart';
import '../../data/ordens_servico_repository.dart';
import '../../domain/assinatura_os.dart';
import '../../domain/falha_os.dart';
import '../../domain/os_detalhe.dart';
import '../../domain/regras_assinatura.dart';
import '../enviar_os.dart';
import 'dialogo_assinar_balcao.dart';

enum _FormaRetirada { tela, celular }

/// A retirada do aparelho, sempre com o cliente na loja: ele assina na tela
/// do balcão ou confirma no próprio celular, por um link gerado na hora.
Future<void> confirmarRetirada(
  BuildContext context, {
  required OsDetalhe os,
  required String empresa,
}) async {
  final forma = await _escolherForma(context);
  if (forma == null || !context.mounted) return;

  switch (forma) {
    case _FormaRetirada.celular:
      await enviarLinkCliente(
        context,
        os: os,
        empresa: empresa,
        finalidade: FinalidadeLink.assinarEntrega,
      );
    case _FormaRetirada.tela:
      await _assinarNaTela(context, os);
  }
}

Future<void> _assinarNaTela(BuildContext context, OsDetalhe os) async {
  final coletada = await pedirAssinaturaNoBalcao(
    context,
    titulo: 'Confirmar retirada',
    texto: textoRetirada(os, data: DateTime.now()),
    nomeCliente: os.cliente.nome,
  );
  if (coletada == null || !context.mounted) return;

  final mensagens = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await container
        .read(assinaturasRepositoryProvider)
        .assinarNoBalcao(
          os.id,
          momento: MomentoAssinatura.entrega,
          nome: coletada.nome,
          tracos: coletada.tracos,
        );
    container.read(atualizacaoOsProvider.notifier).avisar();
    mensagens
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Retirada confirmada. OS concluída.'),
          showCloseIcon: true,
        ),
      );
  } on FalhaOs catch (falha) {
    mensagens
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(falha.mensagem), showCloseIcon: true),
      );
  }
}

Future<_FormaRetirada?> _escolherForma(BuildContext context) {
  return showModalBottomSheet<_FormaRetirada>(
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
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                child: Text(
                  'Confirmar retirada',
                  style: tema.textTheme.titleLarge,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  'Faça com o cliente na sua frente.',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.draw_outlined),
                title: const Text('Assinar nesta tela'),
                subtitle: const Text(
                  'O cliente assina no quadro, aqui no balcão',
                ),
                onTap: () => Navigator.of(context).pop(_FormaRetirada.tela),
              ),
              ListTile(
                leading: const Icon(Icons.smartphone_rounded),
                title: const Text('Confirmar no celular do cliente'),
                subtitle: const Text(
                  'Envia o link agora; ele confirma ali mesmo, na loja',
                ),
                onTap: () => Navigator.of(context).pop(_FormaRetirada.celular),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}
