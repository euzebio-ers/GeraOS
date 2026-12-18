import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/datas.dart';
import '../../../core/formatting/moeda.dart';
import '../../../core/validation/validadores.dart';
import '../../../core/widgets/quadro_assinatura.dart';
import '../../ordens_servico/domain/formatos_os.dart';
import '../../ordens_servico/domain/termo_responsabilidade.dart';
import '../../ordens_servico/pdf/tipo_documento_os.dart';
import '../../ordens_servico/presentation/widgets/dialogo_texto.dart';
import '../../organizacao/domain/dados_empresa.dart';
import '../data/link_cliente_repository.dart';
import '../domain/link_cliente.dart';

/// A página que o cliente abre pelo link do WhatsApp, sem login: aprova ou
/// recusa o orçamento, ou assina a entrada ou a entrega do aparelho.
class LinkClientePage extends ConsumerWidget {
  const LinkClientePage({super.key, required this.token});

  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(linkClienteProvider(token));

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: link.when(
                data: (dados) => switch (dados) {
                  null => const _Aviso(
                    icone: Icons.link_off_rounded,
                    titulo: 'Este link não existe',
                    texto:
                        'Confira se copiou o endereço inteiro ou peça um '
                        'novo link à assistência.',
                  ),
                  LinkCliente valido
                      when valido.situacao == SituacaoLink.valido &&
                          valido.documento != null =>
                    _Formulario(
                      token: token,
                      link: valido,
                      documento: valido.documento!,
                    ),
                  LinkCliente(:final situacao, :final empresaNome) => _Aviso(
                    icone: Icons.link_off_rounded,
                    titulo: switch (situacao) {
                      SituacaoLink.usado => 'Este link já foi usado',
                      SituacaoLink.cancelado => 'Este link foi substituído',
                      _ => 'Este link venceu',
                    },
                    texto: 'Se precisar, peça um novo link à $empresaNome.',
                  ),
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (erro, pilha) => _Aviso(
                  icone: Icons.wifi_off_rounded,
                  titulo: 'Não foi possível abrir',
                  texto: 'Verifique sua conexão e tente de novo.',
                  acao: OutlinedButton(
                    onPressed: () => ref.invalidate(linkClienteProvider(token)),
                    child: const Text('Tentar de novo'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O que o cliente respondeu, para a tela final.
enum _Resposta { aprovado, recusado, assinado }

class _Formulario extends ConsumerStatefulWidget {
  const _Formulario({
    required this.token,
    required this.link,
    required this.documento,
  });

  final String token;
  final LinkCliente link;
  final DocumentoOs documento;

  @override
  ConsumerState<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends ConsumerState<_Formulario> {
  final _formKey = GlobalKey<FormState>();
  late final _nome = TextEditingController(text: widget.documento.cliente);
  final _assinatura = ControleAssinatura();

  bool _concordo = false;

  /// O cliente sem termo pode aceitá-lo aqui, com a mesma assinatura.
  bool _aceitaTermo = false;
  bool _enviando = false;
  String? _erro;
  _Resposta? _resposta;

  bool get _ehAprovacao =>
      widget.link.finalidade == FinalidadeLink.aprovarOrcamento;

  /// Com o termo assinado no balcão, o cliente só confirma, sem desenhar.
  bool get _comTermo => widget.link.temTermo;

  /// O termo exato que o cliente lê aqui. É o mesmo texto que o banco
  /// guarda, com o hash, se ele aceitar.
  late final String _textoTermo = textoTermo(
    empresa: DadosEmpresa(
      nome: widget.link.empresaNome,
      documento: widget.link.empresaDocumento,
      telefone: widget.link.empresaTelefone,
      endereco: widget.link.empresaEndereco,
    ),
    cliente: widget.documento.cliente,
    telefone: widget.link.clienteTelefone,
    data: DateTime.now(),
  );

  @override
  void dispose() {
    _nome.dispose();
    _assinatura.dispose();
    super.dispose();
  }

  String get _titulo => switch (widget.link.finalidade) {
    FinalidadeLink.aprovarOrcamento => 'Aprovar o orçamento',
    FinalidadeLink.assinarEntrada => 'Confirmar a entrada do aparelho',
    FinalidadeLink.assinarEntrega => 'Confirmar a entrega do aparelho',
  };

  String get _declaracao => switch (widget.link.finalidade) {
    FinalidadeLink.aprovarOrcamento =>
      'Autorizo a ${widget.link.empresaNome} a realizar o serviço descrito '
          'acima, no valor total de '
          '${formatarMoeda(widget.documento.valorTotal)}.',
    FinalidadeLink.assinarEntrada =>
      TipoDocumentoOs.comprovanteEntrada.declaracao,
    FinalidadeLink.assinarEntrega => TipoDocumentoOs.laudoEntrega.declaracao,
  };

  Future<void> _enviar({required bool aprovado}) async {
    String? observacao;

    if (aprovado) {
      if (!_formKey.currentState!.validate()) return;
      if (!_comTermo && _assinatura.vazio) {
        setState(() => _erro = 'Assine no quadro antes de confirmar.');
        return;
      }
      if (!_concordo) {
        setState(() => _erro = 'Marque que leu e concorda com a declaração.');
        return;
      }
    } else {
      if (!_formKey.currentState!.validate()) return;
      final motivo = await pedirTexto(
        context,
        titulo: 'Recusar o orçamento',
        rotulo: 'Motivo (opcional)',
        minLinhas: 2,
        maximoCaracteres: 500,
        textoConfirmar: 'Recusar',
        textoDesistir: 'Voltar',
      );
      if (motivo == null) return;
      observacao = motivo.isEmpty ? null : motivo;
    }

    setState(() {
      _enviando = true;
      _erro = null;
    });

    try {
      await ref
          .read(linkClienteRepositoryProvider)
          .responder(
            widget.token,
            nome: _nome.text.trim(),
            tracos: aprovado && !_comTermo ? _assinatura.comoTexto : null,
            aprovado: _ehAprovacao ? aprovado : null,
            observacao: observacao,
            termoTexto: aprovado && !_comTermo && _aceitaTermo
                ? _textoTermo
                : null,
            termoVersao: aprovado && !_comTermo && _aceitaTermo
                ? versaoTermo
                : null,
          );
      if (!mounted) return;
      setState(() {
        _resposta = !_ehAprovacao
            ? _Resposta.assinado
            : (aprovado ? _Resposta.aprovado : _Resposta.recusado);
      });
    } on FalhaLinkCliente catch (falha) {
      if (mounted) {
        setState(() {
          _erro = falha.mensagem;
          _enviando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final documento = widget.documento;
    final empresa = widget.link.empresaNome;

    final resposta = _resposta;
    if (resposta != null) {
      return _Aviso(
        icone: resposta == _Resposta.recusado
            ? Icons.mark_email_read_outlined
            : Icons.check_circle_outline_rounded,
        titulo: switch (resposta) {
          _Resposta.aprovado => 'Orçamento aprovado!',
          _Resposta.recusado => 'Resposta enviada',
          _Resposta.assinado => 'Assinatura registrada',
        },
        texto: switch (resposta) {
          _Resposta.aprovado =>
            'A $empresa já foi avisada e vai começar o serviço.',
          _Resposta.recusado => 'A $empresa vai entrar em contato com você.',
          _Resposta.assinado =>
            'Obrigado! A $empresa já recebeu a sua confirmação.',
        },
      );
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            empresa,
            style: tema.textTheme.titleMedium?.copyWith(
              color: tema.colorScheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(_titulo, style: tema.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'OS ${formatarNumeroOs(documento.numero)} · ${documento.equipamento}',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          _Resumo(documento: documento, finalidade: widget.link.finalidade),
          if (documento.itens.isNotEmpty) ...[
            const SizedBox(height: 16),
            _Itens(documento: documento),
          ],
          const SizedBox(height: 24),
          DecoratedBox(
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_declaracao),
            ),
          ),
          if (!_comTermo) ...[
            const SizedBox(height: 24),
            _OfertaTermo(
              empresa: empresa,
              texto: _textoTermo,
              aceito: _aceitaTermo,
              aoMudar: _enviando
                  ? null
                  : (valor) => setState(() => _aceitaTermo = valor),
            ),
          ],
          const SizedBox(height: 24),
          // O nome vem do cadastro na assistência e não muda aqui.
          TextFormField(
            controller: _nome,
            readOnly: true,
            decoration: const InputDecoration(
              labelText: 'Seu nome',
              helperText: 'Se estiver errado, avise a assistência',
              suffixIcon: Icon(Icons.lock_outline_rounded),
            ),
            validator: Validadores.nome,
          ),
          const SizedBox(height: 16),
          if (_comTermo)
            _AvisoTermo(assinadoEm: widget.link.termoAssinadoEm)
          else ...[
            Text('Sua assinatura', style: tema.textTheme.titleSmall),
            if (_aceitaTermo)
              Text(
                'Vale para esta resposta e para o termo.',
                style: tema.textTheme.bodySmall?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 8),
            QuadroAssinatura(controle: _assinatura),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _enviando ? null : _assinatura.limpar,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Limpar'),
              ),
            ),
          ],
          CheckboxListTile(
            value: _concordo,
            onChanged: _enviando
                ? null
                : (valor) => setState(() => _concordo = valor ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Li e concordo com a declaração acima'),
          ),
          if (_erro != null) ...[
            const SizedBox(height: 8),
            Text(_erro!, style: TextStyle(color: tema.colorScheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _enviando ? null : () => _enviar(aprovado: true),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: _enviando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _comTermo
                        ? (_ehAprovacao ? 'Aprovar orçamento' : 'Confirmar')
                        : (_ehAprovacao ? 'Aprovar e assinar' : 'Assinar'),
                  ),
          ),
          if (_ehAprovacao) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _enviando ? null : () => _enviar(aprovado: false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Recusar orçamento'),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Link válido até ${dataHoraCompleta(widget.link.expiraEm)}. '
            'A assinatura fica registrada com a data e a hora.',
            textAlign: TextAlign.center,
            style: tema.textTheme.bodySmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Para o cliente que ainda não tem o termo: o resumo, o texto completo e
/// o aceite, que é opcional.
class _OfertaTermo extends StatelessWidget {
  const _OfertaTermo({
    required this.empresa,
    required this.texto,
    required this.aceito,
    required this.aoMudar,
  });

  final String empresa;
  final String texto;
  final bool aceito;
  final ValueChanged<bool>? aoMudar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(
      color: tema.colorScheme.onSurfaceVariant,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: tema.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Termo de responsabilidade', style: tema.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Aceite uma vez e pronto: as próximas aprovações e confirmações '
              'da $empresa são feitas só com um toque, sem assinar de novo.',
              style: secundario,
            ),
            const SizedBox(height: 8),
            Text(
              'Resumo: o backup dos dados é seu · o serviço só é feito com o '
              'orçamento aprovado · a retirada é em até 15 dias · seus dados '
              'seguem a LGPD.',
              style: secundario,
            ),
            Theme(
              data: tema.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: const Text('Ler o termo completo'),
                children: [Text(texto)],
              ),
            ),
            CheckboxListTile(
              value: aceito,
              onChanged: aoMudar == null
                  ? null
                  : (valor) => aoMudar!(valor ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Aceito o termo de responsabilidade'),
              subtitle: const Text(
                'Opcional. Vale para os próximos atendimentos.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avisa que vale a assinatura do termo, feita no balcão.
class _AvisoTermo extends StatelessWidget {
  const _AvisoTermo({this.assinadoEm});

  final DateTime? assinadoEm;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final data = assinadoEm;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: tema.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.verified_outlined, color: tema.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Vale a sua assinatura do termo de responsabilidade'
                '${data == null ? '' : ', de ${dataCompleta(data)}'}. '
                'Não é preciso assinar de novo.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// O aparelho e o que foi relatado ou feito, conforme o que se assina.
class _Resumo extends StatelessWidget {
  const _Resumo({required this.documento, required this.finalidade});

  final DocumentoOs documento;
  final FinalidadeLink finalidade;

  @override
  Widget build(BuildContext context) {
    final entrega = finalidade == FinalidadeLink.assinarEntrega;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Linha('Aparelho', documento.equipamento),
            if (documento.numeroSerie != null)
              _Linha('Nº de série / IMEI', documento.numeroSerie!),
            _Linha('Defeito relatado', documento.descricaoProblema),
            if (documento.estadoEntrada != null)
              _Linha('Estado na chegada', documento.estadoEntrada!),
            if (documento.acessorios != null)
              _Linha('Acessórios deixados', documento.acessorios!),
            if (documento.diagnostico != null)
              _Linha('Diagnóstico', documento.diagnostico!),
            if (entrega && documento.servicoRealizado != null)
              _Linha('Serviço realizado', documento.servicoRealizado!),
          ],
        ),
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha(this.rotulo, this.valor);

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo,
            style: tema.textTheme.labelMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(valor),
        ],
      ),
    );
  }
}

/// Peças e serviços, com o valor de cada um e o total.
class _Itens extends StatelessWidget {
  const _Itens({required this.documento});

  final DocumentoOs documento;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Peças e serviços', style: tema.textTheme.titleSmall),
            const SizedBox(height: 8),
            for (final item in documento.itens)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.quantidade == 1
                            ? item.descricao
                            : '${item.descricao} '
                                  '(${item.quantidade.toStringAsFixed(item.quantidade % 1 == 0 ? 0 : 1)}×)',
                      ),
                    ),
                    Text(
                      item.trazidaPeloCliente
                          ? 'do cliente'
                          : formatarMoeda(item.total),
                    ),
                  ],
                ),
              ),
            if (documento.desconto > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Expanded(child: Text('Desconto')),
                    Text('- ${formatarMoeda(documento.desconto)}'),
                  ],
                ),
              ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text('Total', style: tema.textTheme.titleMedium),
                ),
                Text(
                  formatarMoeda(documento.valorTotal),
                  style: tema.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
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

/// Mensagem de página inteira: link inválido, erro ou resposta enviada.
class _Aviso extends StatelessWidget {
  const _Aviso({
    required this.icone,
    required this.titulo,
    required this.texto,
    this.acao,
  });

  final IconData icone;
  final String titulo;
  final String texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icone, size: 64, color: tema.colorScheme.primary),
        const SizedBox(height: 16),
        Text(
          titulo,
          style: tema.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(texto, textAlign: TextAlign.center),
        if (acao != null) ...[const SizedBox(height: 24), acao!],
      ],
    );
  }
}
