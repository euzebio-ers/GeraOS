import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/ajuda/tutorial_page.dart';
import '../../features/ajuda/tutorial_visto.dart';
import '../../features/avisos/presentation/avisos_page.dart';
import '../../features/auth/data/estado_autenticacao.dart';
import '../../features/auth/presentation/cadastro_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/nova_senha_page.dart';
import '../../features/auth/presentation/recuperar_senha_page.dart';
import '../../features/clientes/presentation/cliente_form_page.dart';
import '../../features/clientes/presentation/clientes_page.dart';
import '../../features/clientes/presentation/ficha_cliente_page.dart';
import '../../features/link_cliente/presentation/link_cliente_page.dart';
import '../../features/configuracoes/presentation/configuracoes_page.dart';
import '../../features/inicio/presentation/inicio_page.dart';
import '../../features/ordens_servico/presentation/detalhe_os_page.dart';
import '../../features/ordens_servico/presentation/gravar_os_page.dart';
import '../../features/ordens_servico/presentation/lista_os_page.dart';
import '../../features/ordens_servico/presentation/nova_os_page.dart';
import '../../features/ordens_servico/presentation/pdf_os_page.dart';
import '../../features/organizacao/data/estado_organizacao.dart';
import '../../features/organizacao/presentation/acesso_removido_page.dart';
import '../../features/organizacao/presentation/configurar_organizacao_page.dart';
import '../../features/organizacao/presentation/convite_page.dart';
import '../../features/organizacao/presentation/dados_empresa_page.dart';
import '../../features/organizacao/presentation/equipe_page.dart';
import '../../features/organizacao/presentation/minha_assinatura_page.dart';
import '../../features/organizacao/presentation/preparando_page.dart';
import '../widgets/casca_app.dart';
import 'destino.dart';
import 'rotas.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(estadoAutenticacaoProvider);
  final organizacao = ref.watch(estadoOrganizacaoProvider);

  /// Navegador principal, acima das abas. Telas abertas nele
  /// ocupam a tela inteira, sem a barra de abas embaixo.
  final chaveRaiz = GlobalKey<NavigatorState>();

  final router = GoRouter(
    navigatorKey: chaveRaiz,
    initialLocation: Rotas.paginaInicial,
    refreshListenable: Listenable.merge([auth, organizacao]),
    redirect: (context, state) {
      final local = state.matchedLocation;

      // O link do cliente abre com ou sem login e não passa pelo resto.
      if (Rotas.ehLinkCliente(local)) return null;
      final telaPublica = Rotas.publicas.contains(local);
      final telaDeEntrada = telaPublica || Rotas.entrada.contains(local);

      // Para onde a pessoa queria ir. Nas telas de entrada, ele vem guardado
      // no parâmetro "de"; nas outras, é o próprio endereço pedido.
      final pedido = destinoSeguro(
        telaDeEntrada ? state.uri.queryParameters['de'] : state.uri.toString(),
      );

      // Vai para uma tela de entrada levando o destino junto.
      String irPara(String rota) => pedido == null
          ? rota
          : Uri(path: rota, queryParameters: {'de': pedido}).toString();

      // A tela de um convite abre com ou sem login.
      final telaConvite = Rotas.ehConvite(local);

      // 1. Sem login: só as telas públicas e a do convite.
      if (!auth.logado) {
        return telaPublica || telaConvite ? null : irPara(Rotas.login);
      }

      // 2. Veio pelo link de nova senha: primeiro troca a senha.
      if (auth.recuperandoSenha) {
        return local == Rotas.novaSenha ? null : Rotas.novaSenha;
      }
      if (local == Rotas.novaSenha) return null;

      // 3. Logado, mas a empresa ainda não está pronta. Quem veio por um
      //    convite vai para ele, e não para a tela de criar empresa.
      final convite = telaConvite
          ? local
          : (Rotas.ehConvite(pedido) ? pedido : null);
      final destino = switch (organizacao.situacao) {
        SituacaoOrganizacao.carregando ||
        SituacaoOrganizacao.erro => Rotas.preparando,
        SituacaoOrganizacao.semOrganizacao =>
          convite ?? Rotas.configurarOrganizacao,
        SituacaoOrganizacao.acessoRemovido => convite ?? Rotas.acessoRemovido,
        SituacaoOrganizacao.pronta => null,
      };
      if (destino != null) {
        if (local == destino) return null;
        return destino == convite ? destino : irPara(destino);
      }

      // 4. Primeiro acesso: o tutorial aparece uma vez, antes da Início.
      if (local == Rotas.paginaInicial && !ref.read(tutorialVistoProvider)) {
        return Rotas.tutorial;
      }

      // 5. Tudo pronto: das telas de entrada, segue para onde a pessoa
      //    queria ir, ou para a página inicial.
      return telaDeEntrada ? (pedido ?? Rotas.paginaInicial) : null;
    },
    routes: [
      GoRoute(
        path: Rotas.raiz,
        redirect: (context, state) => Rotas.paginaInicial,
      ),

      // Entrada
      GoRoute(
        path: Rotas.login,
        builder: (context, state) =>
            LoginPage(destino: state.uri.queryParameters['de']),
      ),
      GoRoute(
        path: Rotas.cadastro,
        builder: (context, state) =>
            CadastroPage(destino: state.uri.queryParameters['de']),
      ),
      GoRoute(
        path: Rotas.recuperarSenha,
        builder: (context, state) => const RecuperarSenhaPage(),
      ),
      GoRoute(
        path: Rotas.novaSenha,
        builder: (context, state) => const NovaSenhaPage(),
      ),
      GoRoute(
        path: Rotas.preparando,
        builder: (context, state) => const PreparandoPage(),
      ),
      GoRoute(
        path: Rotas.configurarOrganizacao,
        builder: (context, state) => const ConfigurarOrganizacaoPage(),
      ),
      GoRoute(
        path: Rotas.acessoRemovido,
        builder: (context, state) => const AcessoRemovidoPage(),
      ),

      // Abas
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            CascaApp(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.inicio,
                builder: (context, state) => const InicioPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.ordensServico,
                builder: (context, state) =>
                    ListaOsPage(selecionada: state.uri.queryParameters['os']),
                routes: [
                  // "nova" vem antes de ":id", senão seria lido como um id.
                  GoRoute(
                    path: 'nova',
                    parentNavigatorKey: chaveRaiz,
                    builder: (context, state) => const NovaOsPage(),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: chaveRaiz,
                    builder: (context, state) =>
                        DetalheOsPage(osId: state.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'pdf',
                        parentNavigatorKey: chaveRaiz,
                        builder: (context, state) =>
                            PdfOsPage(osId: state.pathParameters['id']!),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.clientes,
                builder: (context, state) => ClientesPage(
                  selecionado: state.uri.queryParameters['cliente'],
                ),
                routes: [
                  // "novo" vem antes de ":id", senão seria lido como um id.
                  GoRoute(
                    path: 'novo',
                    parentNavigatorKey: chaveRaiz,
                    builder: (context, state) => const ClienteFormPage(),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: chaveRaiz,
                    builder: (context, state) => FichaClientePage(
                      clienteId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'editar',
                        parentNavigatorKey: chaveRaiz,
                        builder: (context, state) => ClienteFormPage(
                          clienteId: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Rotas.mais,
                builder: (context, state) => const ConfiguracoesPage(),
                routes: [
                  GoRoute(
                    path: 'empresa',
                    parentNavigatorKey: chaveRaiz,
                    builder: (context, state) => const DadosEmpresaPage(),
                  ),
                  GoRoute(
                    path: 'equipe',
                    parentNavigatorKey: chaveRaiz,
                    builder: (context, state) => const EquipePage(),
                  ),
                  GoRoute(
                    path: 'assinatura',
                    parentNavigatorKey: chaveRaiz,
                    builder: (context, state) => const MinhaAssinaturaPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // Por cima das abas
      GoRoute(
        path: Rotas.gravarOs,
        builder: (context, state) => const GravarOsPage(),
      ),
      GoRoute(
        path: Rotas.tutorial,
        builder: (context, state) => const TutorialPage(),
      ),
      GoRoute(
        path: Rotas.avisos,
        builder: (context, state) => const AvisosPage(),
      ),
      GoRoute(
        path: '/convite/:token',
        builder: (context, state) =>
            ConvitePage(token: state.pathParameters['token']!),
      ),
      GoRoute(
        path: '/assinar/:token',
        builder: (context, state) =>
            LinkClientePage(token: state.pathParameters['token']!),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
