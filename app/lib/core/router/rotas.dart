/// Endereços das telas do app.
abstract final class Rotas {
  static const raiz = '/';

  // Entrada
  static const login = '/login';
  static const cadastro = '/cadastro';
  static const recuperarSenha = '/recuperar-senha';
  static const novaSenha = '/nova-senha';
  static const preparando = '/preparando';
  static const configurarOrganizacao = '/empresa/nova';
  static const acessoRemovido = '/acesso-removido';

  // Abas
  static const inicio = '/inicio';
  static const ordensServico = '/os';
  static const clientes = '/clientes';
  static const mais = '/mais';

  // Dentro das abas, abertas em tela cheia
  static const novaOs = '/os/nova';
  static String os(String id) => '/os/$id';
  static String pdfOs(String id) => '/os/$id/pdf';
  static String osNaLista(String id) =>
      Uri(path: ordensServico, queryParameters: {'os': id}).toString();
  static const novoCliente = '/clientes/novo';
  static const dadosEmpresa = '/mais/empresa';
  static const equipe = '/mais/equipe';
  static const minhaAssinatura = '/mais/assinatura';
  static String cliente(String id) => '/clientes/$id';
  static String editarCliente(String id) => '/clientes/$id/editar';
  static String clienteNaLista(String id) =>
      Uri(path: clientes, queryParameters: {'cliente': id}).toString();

  // Por cima das abas
  static const gravarOs = '/gravar';
  static const tutorial = '/tutorial';
  static const avisos = '/avisos';
  static String convite(String token) => '/convite/$token';
  static String linkCliente(String token) => '/assinar/$token';

  /// Diz se o endereço é o de um convite, como "/convite/ab12…".
  static bool ehConvite(String? caminho) =>
      caminho != null && RegExp(r'^/convite/[A-Za-z0-9]+$').hasMatch(caminho);

  /// Diz se o endereço é o de um link do cliente, como "/assinar/ab12…".
  static bool ehLinkCliente(String? caminho) =>
      caminho != null && RegExp(r'^/assinar/[A-Za-z0-9]+$').hasMatch(caminho);

  /// Para onde a pessoa vai depois de entrar no app.
  static const paginaInicial = inicio;

  /// Telas acessíveis sem login.
  static const publicas = {login, cadastro, recuperarSenha};

  /// Telas do caminho entre o login e o app pronto para uso.
  static const entrada = {preparando, configurarOrganizacao, acessoRemovido};
}
