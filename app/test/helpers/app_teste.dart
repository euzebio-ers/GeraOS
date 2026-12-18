import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/app.dart';
import 'package:geraos/core/formatting/busca.dart';
import 'package:geraos/core/preferences/preferencias.dart';
import 'package:geraos/features/auth/data/auth_repository.dart';
import 'package:geraos/features/auth/data/estado_autenticacao.dart';
import 'package:geraos/features/auth/domain/falha_autenticacao.dart';
import 'package:geraos/features/auth/domain/resultado_cadastro.dart';
import 'package:geraos/features/avisos/data/avisos_repository.dart';
import 'package:geraos/features/avisos/domain/aviso.dart';
import 'package:geraos/features/clientes/data/clientes_repository.dart';
import 'package:geraos/features/clientes/domain/cliente.dart';
import 'package:geraos/features/clientes/domain/cliente_resumo.dart';
import 'package:geraos/features/link_cliente/data/link_cliente_repository.dart';
import 'package:geraos/features/link_cliente/domain/link_cliente.dart';
import 'package:geraos/features/ordens_servico/data/assinaturas_repository.dart';
import 'package:geraos/features/ordens_servico/data/ordens_servico_repository.dart';
import 'package:geraos/features/ordens_servico/domain/assinatura_os.dart';
import 'package:geraos/features/ordens_servico/domain/campo_laudo.dart';
import 'package:geraos/features/ordens_servico/domain/dados_item.dart';
import 'package:geraos/features/ordens_servico/domain/falha_os.dart';
import 'package:geraos/features/ordens_servico/domain/faturamento.dart';
import 'package:geraos/features/ordens_servico/domain/filtro_status.dart';
import 'package:geraos/features/ordens_servico/domain/nova_os.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/os_resumo.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/ordens_servico/domain/sugestoes_equipamento.dart';
import 'package:geraos/features/organizacao/data/equipe_repository.dart';
import 'package:geraos/features/organizacao/data/estado_organizacao.dart';
import 'package:geraos/features/organizacao/data/minha_assinatura_repository.dart';
import 'package:geraos/features/organizacao/data/organizacao_repository.dart';
import 'package:geraos/features/organizacao/domain/dados_empresa.dart';
import 'package:geraos/features/organizacao/domain/equipe.dart';
import 'package:geraos/features/organizacao/domain/membro_atual.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Versão falsa do estado de login, controlada pelo próprio teste.
class EstadoAutenticacaoFalso extends EstadoAutenticacao {
  EstadoAutenticacaoFalso({
    required this.logado,
    this.recuperandoSenha = false,
    this.primeiroAcesso = false,
  });

  @override
  bool logado;

  @override
  bool recuperandoSenha;

  @override
  bool primeiroAcesso;

  @override
  String? get usuarioId => logado ? 'usuario-teste' : null;

  void alterarLogin(bool valor) {
    logado = valor;
    notifyListeners();
  }

  @override
  void concluirRecuperacao() {
    recuperandoSenha = false;
    primeiroAcesso = false;
    notifyListeners();
  }
}

/// Versão falsa do estado da organização.
class EstadoOrganizacaoFalso extends EstadoOrganizacao {
  EstadoOrganizacaoFalso({
    this.situacao = SituacaoOrganizacao.pronta,
    this.membro,
  });

  @override
  SituacaoOrganizacao situacao;

  @override
  MembroAtual? membro;

  @override
  String? empresaRemovida;

  int recarregamentos = 0;

  /// Simula uma recarga bem-sucedida: a organização fica pronta.
  @override
  Future<void> recarregar() async {
    recarregamentos++;
    situacao = SituacaoOrganizacao.pronta;
    notifyListeners();
  }

  int atualizacoes = 0;

  /// Simula achar o membro de novo: a organização fica pronta.
  @override
  Future<void> atualizarMembro() async {
    atualizacoes++;
    if (situacao == SituacaoOrganizacao.pronta) return;
    situacao = SituacaoOrganizacao.pronta;
    notifyListeners();
  }
}

/// Versão falsa do repositório de autenticação.
class AuthRepositoryFalso implements AuthRepository {
  AuthRepositoryFalso({
    this.falha,
    this.resultadoCadastro = ResultadoCadastro.logado,
  });

  /// Se definida, `entrar` e `cadastrar` lançam esta falha.
  final FalhaAutenticacao? falha;

  /// O que `cadastrar` deve devolver quando não há falha.
  final ResultadoCadastro resultadoCadastro;

  int tentativasDeLogin = 0;
  int saidas = 0;
  int recuperacoesEnviadas = 0;
  String? nomeCadastrado;
  String? organizacaoCadastrada;
  String? caminhoDeVoltaCadastrado;
  String? novaSenhaDefinida;

  @override
  Future<void> entrar({required String email, required String senha}) async {
    tentativasDeLogin++;
    if (falha != null) throw falha!;
  }

  @override
  Future<ResultadoCadastro> cadastrar({
    required String nomeOrganizacao,
    required String nome,
    required String email,
    required String senha,
    String? caminhoDeVolta,
  }) async {
    if (falha != null) throw falha!;
    caminhoDeVoltaCadastrado = caminhoDeVolta;
    nomeCadastrado = nome;
    organizacaoCadastrada = nomeOrganizacao;
    return resultadoCadastro;
  }

  @override
  Future<void> enviarRecuperacaoSenha(String email) async {
    recuperacoesEnviadas++;
  }

  @override
  Future<void> definirNovaSenha(String senha) async {
    novaSenhaDefinida = senha;
  }

  @override
  Future<void> sair() async => saidas++;
}

/// Versão falsa do repositório da organização.
class OrganizacaoRepositoryFalso implements OrganizacaoRepository {
  OrganizacaoRepositoryFalso({this.nome, this.nomeOrganizacao});

  /// Dados que "vieram do cadastro".
  final String? nome;
  final String? nomeOrganizacao;

  String? organizacaoCriada;

  /// O que `buscarDadosEmpresa` devolve.
  DadosEmpresa dadosEmpresa = const DadosEmpresa(nome: 'TecFix Assistência');

  /// Os últimos dados enviados para `salvarDadosEmpresa`.
  DadosEmpresa? dadosSalvos;

  @override
  Future<DadosEmpresa> buscarDadosEmpresa(String organizacaoId) async =>
      dadosEmpresa;

  @override
  Future<void> salvarDadosEmpresa(
    String organizacaoId,
    DadosEmpresa dados,
  ) async {
    dadosSalvos = dados;
  }

  @override
  Future<MembroAtual?> buscarMembroAtual() async => null;

  @override
  DadosCadastro dadosDoCadastro() =>
      (nome: nome, nomeOrganizacao: nomeOrganizacao);

  @override
  Future<void> criarOrganizacao({
    required String nomeOrganizacao,
    required String nomeMembro,
  }) async {
    organizacaoCriada = nomeOrganizacao;
  }

  /// O que `empresaQueRemoveuAcesso` devolve.
  String? empresaQueRemoveu;

  @override
  Future<String?> empresaQueRemoveuAcesso() async => empresaQueRemoveu;
}

/// Versão falsa do repositório de clientes, com uma lista fixa.
class ClientesRepositoryFalso implements ClientesRepository {
  ClientesRepositoryFalso({this.clientes = const []});

  final List<ClienteResumo> clientes;

  /// O último cliente enviado para `salvar`.
  Cliente? salvo;

  @override
  Future<List<ClienteResumo>> listar({String busca = ''}) async {
    final termo = paraBusca(busca);
    return clientes
        .where((cliente) => paraBusca(cliente.nome).contains(termo))
        .toList();
  }

  @override
  Future<Cliente> buscarPorId(String id) async {
    final resumo = clientes.firstWhere((cliente) => cliente.id == id);
    return Cliente(
      id: resumo.id,
      nome: resumo.nome,
      telefone: resumo.telefone,
      email: resumo.email,
    );
  }

  @override
  Future<String> salvar(Cliente cliente) async {
    salvo = cliente;
    return cliente.id ?? 'id-novo';
  }
}

/// Versão falsa do repositório de OS, com dados fixos.
/// As alterações ficam registradas para o teste conferir.
class OrdensServicoRepositoryFalso implements OrdensServicoRepository {
  OrdensServicoRepositoryFalso({
    this.ordens = const [],
    this.detalhes = const {},
    this.sugestoes = const [],
  });

  final List<OsResumo> ordens;

  /// O detalhe de cada OS, pelo id.
  final Map<String, OsDetalhe> detalhes;

  /// O que `sugestoesEquipamentos` devolve.
  final List<SugestaoEquipamento> sugestoes;

  NovaOs? criada;
  StatusOs? statusAlterado;
  String? motivo;
  String? diagnosticoSalvo;
  double? descontoSalvo;
  double? percentualSalvo;
  DadosItem? itemSalvo;
  bool? garantiaSalva;
  String? itemRemovido;

  /// O que `salvarCampoLaudo` recebeu, campo por campo.
  final camposSalvos = <CampoLaudo, String?>{};

  /// O que `faturamentoDoMes` devolve (zero, se não for definido).
  Faturamento? faturamento;

  @override
  Future<OsCriada> criarDigitada(NovaOs os) async {
    criada = os;
    return (id: 'os-teste', numero: 42);
  }

  @override
  Future<List<OsResumo>> listar({
    FiltroStatus filtro = FiltroStatus.todas,
    String busca = '',
    int pagina = 0,
    int? limite,
    String? clienteId,
  }) async {
    final termo = paraBusca(busca);
    final filtradas = ordens.where((os) {
      final noFiltro =
          filtro == FiltroStatus.todas || filtro.status.contains(os.status);
      final naBusca =
          paraBusca(os.clienteNome).contains(termo) ||
          paraBusca(os.equipamento).contains(termo);
      return noFiltro &&
          naBusca &&
          (clienteId == null || os.clienteId == clienteId);
    }).toList();

    final tamanho = limite ?? OrdensServicoRepository.tamanhoPagina;
    return filtradas.skip(pagina * tamanho).take(tamanho).toList();
  }

  @override
  Future<List<SugestaoEquipamento>> sugestoesEquipamentos() async => sugestoes;

  @override
  Future<Map<StatusOs, int>> contarPorStatus() async {
    final contagem = <StatusOs, int>{};
    for (final os in ordens) {
      contagem[os.status] = (contagem[os.status] ?? 0) + 1;
    }
    return contagem;
  }

  @override
  Future<Faturamento> faturamentoDoMes() async =>
      faturamento ??
      Faturamento(mes: DateTime(2026, 11), total: 0, quantidade: 0);

  @override
  Future<OsDetalhe> buscarDetalhe(String id) async {
    final detalhe = detalhes[id];
    if (detalhe == null) throw const OsNaoEncontrada();
    return detalhe;
  }

  @override
  Future<void> alterarStatus(
    String osId,
    StatusOs novo, {
    String? observacao,
  }) async {
    statusAlterado = novo;
    motivo = observacao;
  }

  @override
  Future<void> salvarDiagnostico(String osId, String? diagnostico) async {
    diagnosticoSalvo = diagnostico;
  }

  @override
  Future<void> salvarGarantia(String osId, bool temGarantia) async {
    garantiaSalva = temGarantia;
  }

  @override
  Future<void> salvarCampoLaudo(
    String osId,
    CampoLaudo campo,
    String? valor,
  ) async {
    camposSalvos[campo] = valor;
  }

  @override
  Future<void> salvarDesconto(
    String osId, {
    double? valor,
    double? percentual,
  }) async {
    descontoSalvo = valor;
    percentualSalvo = percentual;
  }

  @override
  Future<void> salvarItem(String osId, DadosItem item) async {
    itemSalvo = item;
  }

  @override
  Future<void> removerItem(String itemId) async {
    itemRemovido = itemId;
  }
}

/// Monta o app completo com dependências falsas.
///
/// Use `esperarAnimacoes: false` em telas com animação contínua
/// (como um indicador de carregamento), que nunca "terminam".
Future<SharedPreferences> montarApp(
  WidgetTester tester,
  EstadoAutenticacao auth, {
  AuthRepository? authRepository,
  EstadoOrganizacao? organizacao,
  OrganizacaoRepository? organizacaoRepository,
  ClientesRepository? clientesRepository,
  OrdensServicoRepository? ordensServicoRepository,
  EquipeRepository? equipeRepository,
  LinkClienteRepository? linkClienteRepository,
  MinhaAssinaturaRepository? minhaAssinaturaRepository,
  AssinaturasRepository? assinaturasRepository,
  AvisosRepository? avisosRepository,
  bool esperarAnimacoes = true,
  bool tutorialVisto = true,
}) async {
  SharedPreferences.setMockInitialValues({'tutorial_visto': tutorialVisto});
  final preferencias = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferenciasProvider.overrideWithValue(preferencias),
        estadoAutenticacaoProvider.overrideWithValue(auth),
        authRepositoryProvider.overrideWithValue(
          authRepository ?? AuthRepositoryFalso(),
        ),
        estadoOrganizacaoProvider.overrideWithValue(
          organizacao ?? EstadoOrganizacaoFalso(),
        ),
        organizacaoRepositoryProvider.overrideWithValue(
          organizacaoRepository ?? OrganizacaoRepositoryFalso(),
        ),
        clientesRepositoryProvider.overrideWithValue(
          clientesRepository ?? ClientesRepositoryFalso(),
        ),
        ordensServicoRepositoryProvider.overrideWithValue(
          ordensServicoRepository ?? OrdensServicoRepositoryFalso(),
        ),
        equipeRepositoryProvider.overrideWithValue(
          equipeRepository ?? EquipeRepositoryFalso(),
        ),
        linkClienteRepositoryProvider.overrideWithValue(
          linkClienteRepository ?? LinkClienteRepositoryFalso(),
        ),
        minhaAssinaturaRepositoryProvider.overrideWithValue(
          minhaAssinaturaRepository ?? MinhaAssinaturaRepositoryFalso(),
        ),
        assinaturasRepositoryProvider.overrideWithValue(
          assinaturasRepository ?? AssinaturasRepositoryFalso(),
        ),
        avisosRepositoryProvider.overrideWithValue(
          avisosRepository ?? AvisosRepositoryFalso(),
        ),
      ],
      child: const GeraOsApp(),
    ),
  );

  if (esperarAnimacoes) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return preferencias;
}

/// Versão falsa do repositório da equipe. As ações ficam registradas
/// para o teste conferir.
class EquipeRepositoryFalso implements EquipeRepository {
  EquipeRepositoryFalso({
    List<MembroEquipe>? membros,
    List<ConvitePendente>? convites,
  }) : membros = membros ?? [],
       convites = convites ?? [];

  final List<MembroEquipe> membros;
  final List<ConvitePendente> convites;

  /// Se definida, criar convite e desativar membro lançam esta falha.
  FalhaEquipe? falha;

  int convitesCriados = 0;
  String? conviteCancelado;
  String? membroDesativado;

  @override
  Future<List<MembroEquipe>> listarMembros() async => membros;

  @override
  Future<List<ConvitePendente>> listarConvitesPendentes() async => convites;

  @override
  Future<ConviteCriado> criarConvite() async {
    final erro = falha;
    if (erro != null) throw erro;
    convitesCriados++;
    return ConviteCriado(
      id: 'convite-$convitesCriados',
      token: 'codigo$convitesCriados',
      expiraEm: DateTime(2026, 12, 6, 14, 30),
    );
  }

  @override
  Future<void> cancelarConvite(String conviteId) async {
    conviteCancelado = conviteId;
    convites.removeWhere((convite) => convite.id == conviteId);
  }

  @override
  Future<void> definirAtivo(String membroId, {required bool ativo}) async {
    final erro = falha;
    if (erro != null) throw erro;
    membroDesativado = membroId;
  }

  /// O que `cadastrarTecnico` recebeu por último.
  ({String nome, String email, String destino})? tecnicoCadastrado;

  @override
  Future<void> cadastrarTecnico({
    required String nome,
    required String email,
    required String destino,
  }) async {
    final erro = falha;
    if (erro != null) throw erro;
    tecnicoCadastrado = (nome: nome, email: email, destino: destino);
  }

  /// O que `verConvite` devolve (null: o convite não vale mais).
  ConviteRecebido? conviteRecebido;

  String? conviteAceito;
  String? nomeAoAceitar;

  @override
  Future<ConviteRecebido?> verConvite(String token) async => conviteRecebido;

  @override
  Future<void> aceitarConvite(String token, {required String nome}) async {
    final erro = falha;
    if (erro != null) throw erro;
    conviteAceito = token;
    nomeAoAceitar = nome;
  }
}

/// Versão falsa do link que o cliente abre sem login.
class LinkClienteRepositoryFalso implements LinkClienteRepository {
  LinkClienteRepositoryFalso({this.link});

  /// O que `ver` devolve (null: o código não existe).
  LinkCliente? link;

  /// Se definida, `responder` lança esta falha.
  FalhaLinkCliente? falha;

  /// O que `responder` recebeu por último.
  ({
    String nome,
    String? tracos,
    bool? aprovado,
    String? observacao,
    String? termoTexto,
  })?
  resposta;

  @override
  Future<LinkCliente?> ver(String token) async => link;

  @override
  Future<void> responder(
    String token, {
    required String nome,
    String? tracos,
    bool? aprovado,
    String? observacao,
    String? termoTexto,
    int? termoVersao,
  }) async {
    final erro = falha;
    if (erro != null) throw erro;
    resposta = (
      nome: nome,
      tracos: tracos,
      aprovado: aprovado,
      observacao: observacao,
      termoTexto: termoTexto,
    );
  }
}

/// Versão falsa da assinatura da pessoa logada.
class MinhaAssinaturaRepositoryFalso implements MinhaAssinaturaRepository {
  MinhaAssinaturaRepositoryFalso({this.assinatura});

  /// A assinatura guardada (null: ainda não cadastrou).
  String? assinatura;

  /// Quantas vezes salvou ou apagou.
  int salvamentos = 0;

  @override
  Future<String?> buscar() async => assinatura;

  @override
  Future<void> salvar(String? tracos) async {
    salvamentos++;
    assinatura = tracos;
  }
}

/// Versão falsa do link para o cliente e da assinatura no balcão.
class AssinaturasRepositoryFalso implements AssinaturasRepository {
  /// Se definida, as ações lançam esta falha.
  FalhaOs? falha;

  /// Para que foi o último link criado.
  FinalidadeLink? finalidadeCriada;

  /// O que a última assinatura no balcão recebeu.
  ({MomentoAssinatura momento, String nome, String tracos})? balcao;

  /// O último termo de responsabilidade assinado.
  ({String clienteId, String nome, String tracos, String texto, int versao})?
  termo;

  @override
  Future<void> assinarTermo(
    String clienteId, {
    required String nome,
    required String tracos,
    required String texto,
    required int versao,
  }) async {
    final erro = falha;
    if (erro != null) throw erro;
    termo = (
      clienteId: clienteId,
      nome: nome,
      tracos: tracos,
      texto: texto,
      versao: versao,
    );
  }

  @override
  Future<LinkCriado> criarLink(String osId, FinalidadeLink finalidade) async {
    final erro = falha;
    if (erro != null) throw erro;
    finalidadeCriada = finalidade;
    return LinkCriado(token: 'abc123', expiraEm: DateTime(2026, 12, 14, 18));
  }

  @override
  Future<void> assinarNoBalcao(
    String osId, {
    required MomentoAssinatura momento,
    required String nome,
    required String tracos,
  }) async {
    final erro = falha;
    if (erro != null) throw erro;
    balcao = (momento: momento, nome: nome, tracos: tracos);
  }
}

/// Versão falsa dos avisos da equipe.
class AvisosRepositoryFalso implements AvisosRepository {
  AvisosRepositoryFalso({List<Aviso>? avisos}) : avisos = avisos ?? [];

  List<Aviso> avisos;

  /// Quantas vezes marcou os avisos como vistos.
  int marcacoes = 0;

  @override
  Future<List<Aviso>> listar() async => avisos;

  @override
  Future<void> marcarVistos() async {
    marcacoes++;
    avisos = [for (final aviso in avisos) aviso.comoVisto];
  }
}
