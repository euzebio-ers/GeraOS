import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatting/datas.dart';
import '../../../../core/widgets/quadro_assinatura.dart';
import '../../../organizacao/data/estado_organizacao.dart';
import '../../../organizacao/data/organizacao_repository.dart';
import '../../../organizacao/domain/dados_empresa.dart';
import '../../data/assinaturas_repository.dart';
import '../../data/ordens_servico_repository.dart';
import '../../domain/assinatura_os.dart';
import '../../domain/falha_os.dart';
import '../../domain/os_detalhe.dart';
import '../../domain/regras_assinatura.dart';
import '../../domain/status_os.dart';
import '../../domain/termo_responsabilidade.dart';
import 'confirmar_retirada.dart';
import 'dialogo_assinar_balcao.dart';

/// O termo de responsabilidade do cliente e as respostas dele na OS.
/// Sem termo, mostra o botão para o cliente assinar no balcão.
class SecaoAssinaturas extends ConsumerWidget {
  const SecaoAssinaturas({super.key, required this.os});

  final OsDetalhe os;

  /// Os dados da empresa para o termo. Sem conexão, só o nome.
  Future<DadosEmpresa> _empresa(WidgetRef ref) async {
    final membro = ref.read(membroAtualProvider);
    final nome = membro?.nomeOrganizacao ?? 'a assistência';
    if (membro == null) return DadosEmpresa(nome: nome);
    try {
      return await ref
          .read(organizacaoRepositoryProvider)
          .buscarDadosEmpresa(membro.organizacaoId);
    } on Exception {
      return DadosEmpresa(nome: nome);
    }
  }

  Future<void> _assinarTermo(BuildContext context, WidgetRef ref) async {
    final empresa = await _empresa(ref);
    if (!context.mounted) return;

    final texto = textoTermo(
      empresa: empresa,
      cliente: os.cliente.nome,
      telefone: os.cliente.telefone,
      data: DateTime.now(),
    );
    final coletada = await pedirAssinaturaNoBalcao(
      context,
      titulo: 'Termo de responsabilidade',
      texto: texto,
      nomeCliente: os.cliente.nome,
    );
    if (coletada == null || !context.mounted) return;

    final mensagens = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(assinaturasRepositoryProvider)
          .assinarTermo(
            os.cliente.id,
            nome: coletada.nome,
            tracos: coletada.tracos,
            texto: texto,
            versao: versaoTermo,
          );
      ref.read(atualizacaoOsProvider.notifier).avisar();
      mensagens
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Termo assinado.'), showCloseIcon: true),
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
    final cliente = os.cliente;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Assinaturas', style: tema.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (cliente.temTermo)
          _CartaoTermo(cliente: cliente)
        else ...[
          Text(
            'O cliente ainda não assinou o termo de responsabilidade. Com o '
            'termo assinado, as aprovações pelo link não pedem assinatura.',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: OutlinedButton.icon(
              onPressed: () => _assinarTermo(context, ref),
              icon: const Icon(Icons.draw_outlined),
              label: const Text('Assinar termo de responsabilidade'),
            ),
          ),
        ],
        if (retiradaPendente(os)) ...[
          Text(
            os.status == StatusOs.entregue
                ? 'Falta confirmar a retirada do aparelho.'
                : 'O aparelho está pronto. Confirme a retirada quando o '
                      'cliente estiver na loja.',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: FilledButton.icon(
              onPressed: () => confirmarRetirada(
                context,
                os: os,
                empresa: ref.read(membroAtualProvider)?.nomeOrganizacao ?? '',
              ),
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('Confirmar retirada'),
            ),
          ),
        ],
        for (final assinatura in os.assinaturas)
          _CartaoAssinatura(assinatura: assinatura),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// O termo já assinado: quem assinou, quando e o desenho.
class _CartaoTermo extends StatelessWidget {
  const _CartaoTermo({required this.cliente});

  final ClienteDaOs cliente;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tracos = cliente.termoAssinatura;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.description_outlined, color: tema.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Termo de responsabilidade assinado',
                    style: tema.textTheme.titleSmall,
                  ),
                  Text(
                    '${cliente.termoNome ?? cliente.nome} · '
                    '${dataCompleta(cliente.termoAssinadoEm!)}',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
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

class _CartaoAssinatura extends StatelessWidget {
  const _CartaoAssinatura({required this.assinatura});

  final AssinaturaOs assinatura;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final recusou = assinatura.aprovado == false;
    final tracos = assinatura.tracos;
    final observacao = assinatura.observacao;
    final origem = assinatura.porTermo
        ? 'aceite pelo link'
        : assinatura.peloLink
        ? 'pelo link'
        : 'no balcão';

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
                    '${assinatura.nome} · $origem · '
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
