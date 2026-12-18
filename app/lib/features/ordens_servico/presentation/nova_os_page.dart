import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ajuda/botao_ajuda.dart';
import '../../ajuda/topicos_ajuda.dart';
import '../../../core/formatting/busca.dart';
import '../../../core/formatting/moeda.dart';
import '../../../core/formatting/telefone.dart';
import '../../../core/router/rotas.dart';
import '../../../core/theme/cores_geraos.dart';
import '../../../core/validation/validadores.dart';
import '../../../core/widgets/campo_autocompletar.dart';
import '../../../core/widgets/lista_formulario.dart';
import '../../../core/widgets/margem_aviso.dart';
import '../../../core/widgets/avatar_iniciais.dart';
import '../../clientes/data/clientes_repository.dart';
import '../../clientes/domain/cliente_resumo.dart';
import '../data/ordens_servico_repository.dart';
import '../domain/campo_laudo.dart';
import '../domain/formatos_os.dart';
import '../domain/nova_os.dart';
import '../domain/sugestoes_equipamento.dart';

class NovaOsPage extends ConsumerStatefulWidget {
  const NovaOsPage({super.key});

  @override
  ConsumerState<NovaOsPage> createState() => _NovaOsPageState();
}

class _NovaOsPageState extends ConsumerState<NovaOsPage> {
  final _formKey = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _focoNome = FocusNode();
  final _focoEquipamento = FocusNode();
  final _telefone = TextEditingController();
  final _email = TextEditingController();
  final _equipamento = TextEditingController();
  final _defeito = TextEditingController();
  final _numeroSerie = TextEditingController();
  final _estadoEntrada = TextEditingController();
  final _acessorios = TextEditingController();
  final _valor = TextEditingController();

  /// Cliente escolhido na busca. `null` quando é um cliente novo.
  ClienteResumo? _cliente;
  bool _salvando = false;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    _focoNome.dispose();
    _focoEquipamento.dispose();
    _telefone.dispose();
    _email.dispose();
    _equipamento.dispose();
    _defeito.dispose();
    _numeroSerie.dispose();
    _estadoEntrada.dispose();
    _acessorios.dispose();
    _valor.dispose();
    super.dispose();
  }

  /// Sugestões de clientes já cadastrados enquanto o nome é digitado.
  Future<Iterable<ClienteResumo>> _sugerirClientes(String texto) async {
    final termo = texto.trim();
    if (termo.isEmpty) return const [];
    try {
      final clientes = await ref
          .read(clientesRepositoryProvider)
          .listar(busca: termo);
      return ordenarPorRelevancia(
        clientes,
        termo,
        (cliente) => cliente.nome,
      ).take(8);
    } on Exception {
      return const [];
    }
  }

  /// Sugestões de aparelhos: os da empresa primeiro, depois os da lista geral.
  List<SugestaoEquipamento> _sugerirEquipamentos(String texto) {
    final daEmpresa =
        ref.read(sugestoesEquipamentosProvider).value ??
        const <SugestaoEquipamento>[];
    return sugerirEquipamentos(texto, daEmpresa);
  }

  void _trocarCliente() {
    setState(() {
      _cliente = null;
      _nome.clear();
      _telefone.clear();
      _email.clear();
    });
  }

  /// Cliente novo: telefone válido e, sem e-mail, obrigatório (RN003).
  String? _validarTelefone(String? valor) {
    final erro = Validadores.telefoneOpcional(valor);
    if (erro != null) return erro;
    final semTelefone = (valor ?? '').trim().isEmpty;
    final semEmail = _email.text.trim().isEmpty;
    return semTelefone && semEmail ? 'Informe o telefone ou o e-mail.' : null;
  }

  Future<void> _criar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _salvando = true;
      _erro = null;
    });

    String? ouNulo(String texto) => texto.trim().isEmpty ? null : texto.trim();
    final cliente = _cliente;

    final os = NovaOs(
      clienteId: cliente?.id,
      clienteNome: cliente == null ? _nome.text.trim() : null,
      clienteTelefone: cliente == null
          ? telefoneParaE164(_telefone.text)
          : null,
      clienteEmail: cliente == null ? ouNulo(_email.text) : null,
      equipamento: _equipamento.text.trim(),
      descricaoProblema: _defeito.text.trim(),
      acessorios: ouNulo(_acessorios.text),
      numeroSerie: CampoLaudo.numeroSerie.normalizar(_numeroSerie.text),
      estadoEntrada: CampoLaudo.estadoEntrada.normalizar(_estadoEntrada.text),
      valorEstimado: textoParaValor(_valor.text),
    );

    final mensagens = ScaffoldMessenger.of(context);
    final margem = margemDoAviso(context);

    try {
      final criada = await ref
          .read(ordensServicoRepositoryProvider)
          .criarDigitada(os);
      ref.invalidate(listaClientesProvider);
      ref.read(atualizacaoOsProvider.notifier).avisar();
      mensagens.showSnackBar(
        SnackBar(
          content: Text('OS ${formatarNumeroOs(criada.numero)} criada.'),
          margin: margem,
        ),
      );
      if (mounted) context.pushReplacement(Rotas.os(criada.id));
    } on Exception {
      if (mounted) {
        setState(() {
          _salvando = false;
          _erro =
              'Não foi possível criar a OS. '
              'Verifique sua conexão e tente novamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cliente = _cliente;
    // Só para carregar (e manter) a lista de aparelhos da empresa.
    ref.watch(sugestoesEquipamentosProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Criar OS'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => context.push(Rotas.gravarOs),
              style: TextButton.styleFrom(
                foregroundColor: context.cores.microfone,
              ),
              icon: const Icon(Icons.mic_none_rounded),
              label: const Text('Falar'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _formKey,
              child: ListaFormulario(
                padding: const EdgeInsets.all(20),
                children: [
                  const _TituloSecao('Cliente'),
                  if (cliente != null)
                    _ClienteEscolhido(
                      cliente: cliente,
                      aoTrocar: _salvando ? null : _trocarCliente,
                    )
                  else ...[
                    CampoAutocompletar<ClienteResumo>(
                      controller: _nome,
                      focusNode: _focoNome,
                      opcoes: _sugerirClientes,
                      textoDaOpcao: (cliente) => cliente.nome,
                      aoEscolher: (cliente) =>
                          setState(() => _cliente = cliente),
                      construirOpcao: (context, cliente, destacada) => ListTile(
                        leading: AvatarIniciais(
                          nome: cliente.nome,
                          tamanho: 36,
                        ),
                        title: Text(cliente.nome),
                        subtitle: cliente.telefone == null
                            ? null
                            : Text(formatarTelefone(cliente.telefone!)),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Nome completo *',
                        hintText: 'Digite para buscar ou cadastrar',
                      ),
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: Validadores.nomeCliente,
                      enabled: !_salvando,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _telefone,
                      decoration: const InputDecoration(
                        labelText: 'WhatsApp / telefone com DDD',
                        hintText: '(71) 99999-9999',
                      ),
                      keyboardType: TextInputType.phone,
                      inputFormatters: [MascaraTelefone()],
                      textInputAction: TextInputAction.next,
                      validator: _validarTelefone,
                      enabled: !_salvando,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _email,
                      decoration: const InputDecoration(
                        labelText: 'E-mail',
                        hintText: 'opcional',
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: Validadores.emailOpcional,
                      enabled: !_salvando,
                    ),
                  ],
                  const SizedBox(height: 28),
                  const _TituloSecao('Equipamento'),
                  CampoAutocompletar<SugestaoEquipamento>(
                    controller: _equipamento,
                    focusNode: _focoEquipamento,
                    opcoes: _sugerirEquipamentos,
                    textoDaOpcao: (sugestao) => sugestao.nome,
                    aoEscolher: (_) {},
                    construirOpcao: (context, sugestao, destacada) => ListTile(
                      dense: true,
                      leading: Icon(
                        sugestao.daEmpresa
                            ? Icons.history
                            : Icons.devices_other,
                        size: 20,
                      ),
                      title: Text(sugestao.nome),
                      subtitle: sugestao.daEmpresa
                          ? Text(
                              sugestao.usos == 1
                                  ? '1 OS na sua empresa'
                                  : '${sugestao.usos} OS na sua empresa',
                            )
                          : null,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Aparelho, marca e modelo *',
                      hintText: 'Ex.: Notebook Dell Inspiron 15',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    validator: Validadores.equipamento,
                    enabled: !_salvando,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _numeroSerie,
                    decoration: const InputDecoration(
                      labelText: 'Nº de série / IMEI',
                      hintText: 'opcional',
                    ),
                    maxLength: 40,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.next,
                    validator: CampoLaudo.numeroSerie.validar,
                    enabled: !_salvando,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _defeito,
                    decoration: const InputDecoration(
                      labelText: 'Defeito relatado *',
                      hintText: 'O que o cliente disse?',
                      alignLabelWithHint: true,
                    ),
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validadores.defeito,
                    enabled: !_salvando,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _estadoEntrada,
                    decoration: const InputDecoration(
                      labelText: 'Estado na chegada',
                      hintText: 'Ex.: risco na tela, tampa trincada',
                      alignLabelWithHint: true,
                    ),
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    enabled: !_salvando,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _acessorios,
                    decoration: const InputDecoration(
                      labelText: 'Acessórios deixados',
                      hintText: 'Ex.: carregador, capinha',
                    ),
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    enabled: !_salvando,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _valor,
                    decoration: const InputDecoration(
                      labelText: 'Valor estimado (R\$)',
                      hintText: 'a orçar',
                      suffixIcon: BotaoAjuda(TopicoAjuda.valorEstimado),
                      prefixText: 'R\$ ',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [MascaraMoeda()],
                    validator: Validadores.valorOpcional,
                    enabled: !_salvando,
                    onFieldSubmitted: (_) => _criar(),
                  ),
                  if (_erro != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _erro!,
                      style: TextStyle(color: tema.colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _salvando ? null : _criar,
                    child: _salvando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Criar OS'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Título de seção em letras maiúsculas, como no protótipo ("CLIENTE").
class _TituloSecao extends StatelessWidget {
  const _TituloSecao(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        texto.toUpperCase(),
        style: tema.textTheme.labelLarge?.copyWith(
          color: tema.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// Cartão do cliente escolhido na busca, com a opção de trocar.
class _ClienteEscolhido extends StatelessWidget {
  const _ClienteEscolhido({required this.cliente, required this.aoTrocar});

  final ClienteResumo cliente;
  final VoidCallback? aoTrocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final contato = cliente.telefone != null
        ? formatarTelefone(cliente.telefone!)
        : cliente.email;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            AvatarIniciais(nome: cliente.nome),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cliente.nome, style: tema.textTheme.titleMedium),
                  if (contato != null)
                    Text(
                      contato,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            TextButton(onPressed: aoTrocar, child: const Text('Trocar')),
          ],
        ),
      ),
    );
  }
}
