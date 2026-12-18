import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ajuda/botao_ajuda.dart';
import '../../ajuda/topicos_ajuda.dart';
import '../../../core/formatting/datas.dart';
import '../../../core/formatting/moeda.dart';
import '../../../core/formatting/telefone.dart';
import '../../../core/widgets/avatar_iniciais.dart';
import '../../../core/widgets/lista_formulario.dart';
import '../../../core/widgets/margem_aviso.dart';
import '../../organizacao/data/estado_organizacao.dart';
import '../data/ordens_servico_repository.dart';
import '../domain/assinatura_os.dart';
import '../domain/campo_laudo.dart';
import '../domain/falha_os.dart';
import '../domain/formatos_os.dart';
import '../domain/os_detalhe.dart';
import '../domain/regras_assinatura.dart';
import '../domain/status_os.dart';
import 'enviar_os.dart';
import 'widgets/cartao_equipamento.dart';
import 'widgets/confirmar_retirada.dart';
import 'widgets/dialogo_desconto.dart';
import 'widgets/dialogo_item.dart';
import 'widgets/dialogo_texto.dart';
import 'widgets/etiqueta_status.dart';
import 'widgets/folha_status.dart';
import 'widgets/secao_assinaturas.dart';

class DetalheOsPage extends ConsumerWidget {
  const DetalheOsPage({super.key, required this.osId});

  final String osId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(detalheOsProvider(osId))
        .when(
          skipLoadingOnReload: true,
          loading: () => Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (erro, pilha) => Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      erro is OsNaoEncontrada
                          ? 'Esta OS não foi encontrada.'
                          : 'Não foi possível carregar a OS. '
                                'Verifique sua conexão.',
                      textAlign: TextAlign.center,
                    ),
                    if (erro is! OsNaoEncontrada) ...[
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () =>
                            ref.invalidate(detalheOsProvider(osId)),
                        child: const Text('Tentar de novo'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          data: (os) => _Detalhe(os: os),
        );
  }
}

class _Detalhe extends ConsumerWidget {
  const _Detalhe({required this.os});

  final OsDetalhe os;

  /// OS entregue ou cancelada não aceita mais mudanças no orçamento.
  bool get _editavel =>
      os.status != StatusOs.entregue && os.status != StatusOs.cancelada;

  /// Executa uma alteração, avisa as telas e mostra o resultado.
  /// Devolve se deu certo.
  Future<bool> _executar(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(OrdensServicoRepository repositorio) acao,
    String sucesso,
  ) async {
    final mensagens = ScaffoldMessenger.of(context);
    // Aberta ao lado da lista, a OS fica dentro do Scaffold da lista, e o
    // aviso cobriria "Enviar OS" e "Mudar status": por isso sobe.
    final aoLadoDaLista = Scaffold.maybeOf(context) != null;
    final margem = margemDoAviso(context, acima: aoLadoDaLista ? 72 : 0);
    try {
      await acao(ref.read(ordensServicoRepositoryProvider));
      ref.read(atualizacaoOsProvider.notifier).avisar();
      mensagens
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(sucesso),
            duration: const Duration(seconds: 3),
            showCloseIcon: true,
            margin: margem,
          ),
        );
      return true;
    } on FalhaOs catch (falha) {
      mensagens
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(falha.mensagem),
            showCloseIcon: true,
            margin: margem,
          ),
        );
      return false;
    }
  }

  Future<void> _mudarStatus(
    BuildContext context,
    WidgetRef ref, {
    required bool ehAdmin,
  }) async {
    // Sem a aprovação do orçamento registrada pelo link, começar o serviço
    // pede como o cliente aprovou (fica no histórico, como prova).
    final semAprovacao = !jaAssinou(os, MomentoAssinatura.aprovacao);
    final novo = await escolherStatus(
      context,
      atual: os.status,
      podeReabrir: ehAdmin,
      pedeMotivoAoIniciar: semAprovacao,
    );
    if (novo == null || !context.mounted) return;

    final reabrindo = os.status == StatusOs.entregue;
    String? motivo;
    if (novo == StatusOs.cancelada || reabrindo) {
      motivo = await pedirTexto(
        context,
        titulo: reabrindo ? 'Reabrir OS' : 'Cancelar OS',
        rotulo: 'Motivo',
        ajuda: 'Fica registrado no histórico da OS.',
        obrigatorio: true,
        minLinhas: 2,
        maximoCaracteres: 500,
        textoConfirmar: reabrindo ? 'Reabrir' : 'Confirmar cancelamento',
        textoDesistir: 'Voltar',
      );
      if (motivo == null || !context.mounted) return;
    } else if (novo == StatusOs.emAndamento && semAprovacao) {
      motivo = await pedirTexto(
        context,
        titulo: 'Começar sem aprovação pelo link',
        rotulo: 'Como o cliente aprovou?',
        ajuda:
            'Ex.: aprovou no balcão, por telefone, garantia sem custo. '
            'Fica registrado no histórico da OS.',
        obrigatorio: true,
        minLinhas: 2,
        maximoCaracteres: 500,
        textoConfirmar: 'Começar serviço',
        textoDesistir: 'Voltar',
      );
      if (motivo == null || !context.mounted) return;
    }

    final alterou = await _executar(
      context,
      ref,
      (repositorio) =>
          repositorio.alterarStatus(os.id, novo, observacao: motivo),
      'Status alterado para ${novo.rotuloDetalhado}.',
    );

    // Entregou o aparelho: já pede a confirmação da retirada.
    if (alterou &&
        novo == StatusOs.entregue &&
        retiradaPendente(os) &&
        context.mounted) {
      await confirmarRetirada(
        context,
        os: os,
        empresa: ref.read(membroAtualProvider)?.nomeOrganizacao ?? '',
      );
    }
  }

  Future<void> _editarDiagnostico(BuildContext context, WidgetRef ref) async {
    final texto = await pedirTexto(
      context,
      titulo: 'Diagnóstico',
      rotulo: 'O que foi encontrado',
      inicial: os.diagnostico,
      minLinhas: 3,
      maximoCaracteres: 4000,
    );
    if (texto == null || !context.mounted) return;

    await _executar(
      context,
      ref,
      (repositorio) =>
          repositorio.salvarDiagnostico(os.id, texto.isEmpty ? null : texto),
      'Diagnóstico salvo.',
    );
  }

  Future<void> _editarCampoLaudo(
    BuildContext context,
    WidgetRef ref,
    CampoLaudo campo,
  ) async {
    final texto = await pedirCampoLaudo(
      context,
      campo,
      inicial: campo.valorEm(os),
    );
    if (texto == null || !context.mounted) return;

    await _executar(
      context,
      ref,
      (repositorio) =>
          repositorio.salvarCampoLaudo(os.id, campo, campo.normalizar(texto)),
      campo.mensagemSalvo,
    );
  }

  Future<void> _alterarGarantia(
    BuildContext context,
    WidgetRef ref,
    bool temGarantia,
  ) {
    return _executar(
      context,
      ref,
      (repositorio) => repositorio.salvarGarantia(os.id, temGarantia),
      temGarantia ? 'OS com garantia.' : 'OS sem garantia.',
    );
  }

  Future<void> _editarItem(
    BuildContext context,
    WidgetRef ref, [
    ItemOs? item,
  ]) async {
    final resultado = await editarItem(context, item: item);
    if (resultado == null || !context.mounted) return;

    switch (resultado) {
      case SalvarItem(:final dados):
        await _executar(
          context,
          ref,
          (repositorio) => repositorio.salvarItem(os.id, dados),
          item == null ? 'Item adicionado.' : 'Item atualizado.',
        );
      case RemoverItem():
        await _executar(
          context,
          ref,
          (repositorio) => repositorio.removerItem(item!.id),
          'Item removido.',
        );
    }
  }

  Future<void> _editarDesconto(BuildContext context, WidgetRef ref) async {
    final desconto = await editarDesconto(
      context,
      subtotal: os.subtotal,
      descontoAtual: os.desconto,
      percentualAtual: os.descontoPercentual,
    );
    if (desconto == null || !context.mounted) return;

    await _executar(
      context,
      ref,
      (repositorio) => repositorio.salvarDesconto(
        os.id,
        valor: desconto.valor,
        percentual: desconto.percentual,
      ),
      'Desconto salvo.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ehAdmin =
        ref.watch(estadoOrganizacaoProvider).membro?.ehAdmin ?? false;
    final podeMudarStatus =
        os.status.proximos.isNotEmpty ||
        (os.status == StatusOs.entregue && ehAdmin);

    return Scaffold(
      appBar: AppBar(title: Text('OS ${formatarNumeroOs(os.numero)}')),
      body: ListaFormulario(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          _Cabecalho(os: os),
          const SizedBox(height: 16),
          _CartaoCliente(cliente: os.cliente),
          const SizedBox(height: 12),
          CartaoEquipamento(
            os: os,
            aoEditarCampo: _editavel
                ? (campo) => _editarCampoLaudo(context, ref, campo)
                : null,
            aoEditarDiagnostico: _editavel
                ? () => _editarDiagnostico(context, ref)
                : null,
            aoAlterarGarantia: _editavel
                ? (valor) => _alterarGarantia(context, ref, valor)
                : null,
          ),
          const SizedBox(height: 12),
          _CartaoOrcamento(
            os: os,
            aoEditarItem: _editavel
                ? (item) => _editarItem(context, ref, item)
                : null,
            aoAdicionarItem: _editavel ? () => _editarItem(context, ref) : null,
            aoEditarDesconto: _editavel
                ? () => _editarDesconto(context, ref)
                : null,
          ),
          const SizedBox(height: 24),
          SecaoAssinaturas(os: os),
          _Historico(os: os),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => enviarOs(
                    context,
                    os: os,
                    empresa:
                        ref.read(membroAtualProvider)?.nomeOrganizacao ?? '',
                  ),
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Enviar OS'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: podeMudarStatus
                      ? () => _mudarStatus(context, ref, ehAdmin: ehAdmin)
                      : null,
                  child: const Text('Mudar status'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Status, quando e por quem a OS foi aberta, e as etapas.
class _Cabecalho extends StatelessWidget {
  const _Cabecalho({required this.os});

  final OsDetalhe os;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final por = os.criadoPorNome == null ? '' : ' · por ${os.criadoPorNome}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            EtiquetaStatus(os.status),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Aberta ${dataHoraCurta(os.criadoEm)}$por',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const BotaoAjuda(TopicoAjuda.statusOs),
          ],
        ),
        const SizedBox(height: 16),
        if (os.status == StatusOs.cancelada)
          Text(
            'Esta OS foi cancelada.',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          )
        else
          _Etapas(status: os.status),
      ],
    );
  }
}

/// Barra de progresso em 4 etapas: Pendente, Em andamento, Pronta, Concluída.
class _Etapas extends StatelessWidget {
  const _Etapas({required this.status});

  final StatusOs status;

  static const _rotulos = ['Pendente', 'Em andamento', 'Pronta', 'Concluída'];

  int get _etapaAtual => switch (status) {
    StatusOs.aberta || StatusOs.emAnalise || StatusOs.aguardandoAprovacao => 0,
    StatusOs.emAndamento => 1,
    StatusOs.pronta => 2,
    StatusOs.entregue => 3,
    StatusOs.cancelada => -1,
  };

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final atual = _etapaAtual;

    return Semantics(
      label: 'Etapa ${atual + 1} de 4: ${_rotulos[atual]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < _rotulos.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: i < _rotulos.length - 1 ? 6 : 0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= atual
                            ? tema.colorScheme.primary
                            : tema.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: Text(
                        _rotulos[i],
                        maxLines: 1,
                        style: tema.textTheme.labelSmall?.copyWith(
                          fontWeight: i <= atual
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: i <= atual
                              ? tema.colorScheme.onSurface
                              : tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Título pequeno em maiúsculas: "EQUIPAMENTO", "ORÇAMENTO".
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        texto.toUpperCase(),
        style: tema.textTheme.labelMedium?.copyWith(
          color: tema.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _CartaoCliente extends StatelessWidget {
  const _CartaoCliente({required this.cliente});

  final ClienteDaOs cliente;

  Future<void> _abrir(BuildContext context, Uri endereco) async {
    final mensagens = ScaffoldMessenger.of(context);
    final abriu = await launchUrl(
      endereco,
      mode: LaunchMode.externalApplication,
    );
    if (!abriu) {
      mensagens.showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir neste aparelho.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final telefone = cliente.telefone;
    final quantidade = cliente.quantidadeOs == 1
        ? '1 OS'
        : '${cliente.quantidadeOs} OS';
    final contato = telefone != null
        ? '${formatarTelefone(telefone)} · $quantidade'
        : quantidade;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                AvatarIniciais(nome: cliente.nome),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cliente.nome, style: tema.textTheme.titleMedium),
                      Text(
                        contato,
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: telefone == null
                        ? null
                        : () => _abrir(
                            context,
                            Uri(scheme: 'tel', path: telefone),
                          ),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('Ligar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: telefone == null
                        ? null
                        : () => _abrir(
                            context,
                            Uri.https('wa.me', '/${apenasDigitos(telefone)}'),
                          ),
                    icon: const Icon(Icons.chat_outlined),
                    label: const Text('Conversar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CartaoOrcamento extends StatelessWidget {
  const _CartaoOrcamento({
    required this.os,
    this.aoEditarItem,
    this.aoAdicionarItem,
    this.aoEditarDesconto,
  });

  final OsDetalhe os;
  final void Function(ItemOs item)? aoEditarItem;
  final VoidCallback? aoAdicionarItem;
  final VoidCallback? aoEditarDesconto;

  /// 1.0 → "1"; 1.5 → "1,5".
  static String _quantidade(double valor) => valor == valor.roundToDouble()
      ? valor.toInt().toString()
      : valor.toString().replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final editarItem = aoEditarItem;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Expanded(child: _Rotulo('Orçamento')),
                BotaoAjuda(TopicoAjuda.orcamento),
              ],
            ),
            if (os.itens.isEmpty)
              Text(
                'Ainda sem orçamento (a orçar).',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            for (final item in os.itens)
              InkWell(
                onTap: editarItem == null ? null : () => editarItem(item),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.quantidade == 1
                              ? item.descricao
                              : '${_quantidade(item.quantidade)} × '
                                    '${item.descricao}',
                        ),
                      ),
                      if (item.trazidaPeloCliente)
                        Text(
                          'peça do cliente',
                          style: TextStyle(
                            fontStyle: FontStyle.italic,
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                        )
                      else
                        Text(formatarMoeda(item.total)),
                      if (editarItem != null) const _IconeEditar(),
                    ],
                  ),
                ),
              ),
            if (os.desconto > 0)
              InkWell(
                onTap: aoEditarDesconto,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          os.descontoPercentual == null
                              ? 'Desconto'
                              : 'Desconto (${formatarPercentual(os.descontoPercentual!)})',
                        ),
                      ),
                      Text('− ${formatarMoeda(os.desconto)}'),
                      if (aoEditarDesconto != null) const _IconeEditar(),
                    ],
                  ),
                ),
              ),
            if (aoAdicionarItem != null) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: aoAdicionarItem,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Adicionar item'),
                  ),
                  if (os.itens.isNotEmpty && os.desconto == 0)
                    TextButton(
                      onPressed: aoEditarDesconto,
                      child: const Text('Dar desconto'),
                    ),
                ],
              ),
            ],
            if (os.itens.isNotEmpty) ...[
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text('Total', style: tema.textTheme.titleLarge),
                  ),
                  Text(
                    formatarMoeda(os.valorTotal),
                    style: tema.textTheme.titleLarge,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Uma linha da linha do tempo da OS.
class _Evento {
  const _Evento({
    required this.titulo,
    required this.quando,
    this.quem,
    this.observacao,
  });

  final String titulo;
  final DateTime quando;
  final String? quem;
  final String? observacao;
}

class _Historico extends StatelessWidget {
  const _Historico({required this.os});

  final OsDetalhe os;

  String _titulo(RegistroHistorico registro) {
    final anterior = registro.statusAnterior;
    if (anterior == null) {
      return os.origem == 'audio' ? 'OS criada por áudio' : 'OS criada';
    }
    return '${anterior.rotuloDetalhado} → '
        '${registro.statusNovo.rotuloDetalhado}';
  }

  /// As mudanças de status e, quando houver, a troca do orçamento inicial,
  /// da mais nova para a mais antiga.
  List<_Evento> _eventos() {
    final eventos = [
      for (final registro in os.historico)
        _Evento(
          titulo: _titulo(registro),
          quando: registro.alteradoEm,
          quem: registro.alteradoPorNome,
          observacao: registro.observacao,
        ),
    ];

    final valor = os.estimativaInicial;
    final quando = os.estimativaSubstituidaEm;
    if (valor != null && quando != null) {
      final troca = _Evento(
        titulo: 'Orçamento inicial substituído',
        quando: quando,
        observacao:
            'Estimativa de ${formatarMoeda(valor)} trocada pelos itens da OS.',
      );
      // O histórico já vem do mais novo para o mais antigo.
      final indice = eventos.indexWhere((e) => !e.quando.isAfter(quando));
      eventos.insert(indice == -1 ? eventos.length : indice, troca);
    }
    return eventos;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(
      color: tema.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Histórico', style: tema.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final evento in _eventos())
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(evento.titulo, style: tema.textTheme.titleSmall),
                      Text(
                        [
                          if (evento.quem != null) evento.quem!,
                          dataHoraCurta(evento.quando),
                        ].join(' · '),
                        style: secundario,
                      ),
                      if (evento.observacao != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(evento.observacao!),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Lápis pequeno que avisa que o valor ao lado pode ser editado.
class _IconeEditar extends StatelessWidget {
  const _IconeEditar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Icon(
        Icons.edit_outlined,
        size: 16,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
