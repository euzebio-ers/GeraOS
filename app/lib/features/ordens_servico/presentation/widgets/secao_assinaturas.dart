import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatting/datas.dart';
import '../../../../core/widgets/quadro_assinatura.dart';
import '../../data/assinaturas_repository.dart';
import '../../data/ordens_servico_repository.dart';
import '../../domain/assinatura_os.dart';
import '../../domain/falha_os.dart';
import '../../domain/os_detalhe.dart';
import '../../domain/regras_assinatura.dart';
import 'dialogo_assinar_balcao.dart';

/// As assinaturas e respostas do cliente na OS, e os botões para ele
/// assinar no balcão. Some quando não há nada para mostrar.
class SecaoAssinaturas extends ConsumerWidget {
  const SecaoAssinaturas({super.key, required this.os});

  final OsDetalhe os;

  Future<void> _assinarNoBalcao(
    BuildContext context,
    WidgetRef ref,
    MomentoAssinatura momento,
  ) async {
    final coletada = await pedirAssinaturaNoBalcao(
      context,
      momento: momento,
      nomeCliente: os.cliente.nome,
    );
    if (coletada == null || !context.mounted) return;

    final mensagens = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(assinaturasRepositoryProvider)
          .assinarNoBalcao(
            os.id,
            momento: momento,
            nome: coletada.nome,
            tracos: coletada.tracos,
          );
      ref.read(atualizacaoOsProvider.notifier).avisar();
      mensagens
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Assinatura registrada.'),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final momentos = momentosNoBalcao(os);
    if (os.assinaturas.isEmpty && momentos.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Assinaturas', style: tema.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (os.assinaturas.isEmpty)
          Text(
            'O cliente ainda não assinou nada nesta OS.',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        for (final assinatura in os.assinaturas)
          _CartaoAssinatura(assinatura: assinatura),
        for (final momento in momentos)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () => _assinarNoBalcao(context, ref, momento),
              icon: const Icon(Icons.draw_outlined),
              label: Text(
                momento == MomentoAssinatura.entrada
                    ? 'Assinar entrada no balcão'
                    : 'Assinar entrega no balcão',
              ),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _CartaoAssinatura extends StatelessWidget {
  const _CartaoAssinatura({required this.assinatura});

  final AssinaturaOs assinatura;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final recusou = assinatura.aprovado == false;
    final tracos = assinatura.tracos;
    final observacao = assinatura.observacao;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              recusou ? Icons.cancel_outlined : Icons.verified_outlined,
              color: recusou
                  ? tema.colorScheme.error
                  : tema.colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(assinatura.titulo, style: tema.textTheme.titleSmall),
                  Text(
                    '${assinatura.nome} · '
                    '${assinatura.peloLink ? 'pelo link' : 'no balcão'} · '
                    '${dataHoraCurta(assinatura.assinadoEm)}',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (observacao != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Motivo: $observacao'),
                    ),
                  if (tracos != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        width: 180,
                        child: DesenhoAssinatura(tracos: tracos),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
