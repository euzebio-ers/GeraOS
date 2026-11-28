import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/rotas.dart';
import 'botao_ajuda.dart';
import 'topicos_ajuda.dart';
import 'tutorial_visto.dart';

/// Um passo do tutorial.
typedef PassoTutorial = ({
  IconData icone,
  String titulo,
  String texto,
  TopicoAjuda? saibaMais,
});

/// Os passos do tutorial "Como usar o GeraOS".
const passosTutorial = <PassoTutorial>[
  (
    icone: Icons.handyman_outlined,
    titulo: 'Bem-vindo ao GeraOS',
    texto:
        'Crie, acompanhe e envie as ordens de serviço da sua assistência, '
        'do balcão até a entrega do aparelho.',
    saibaMais: null,
  ),
  (
    icone: Icons.note_add_outlined,
    titulo: 'Crie a OS em segundos',
    texto:
        'Toque em "Criar OS", busque o cliente ou cadastre na hora, e '
        'informe o aparelho e o defeito. O número da OS é gerado sozinho.',
    saibaMais: TopicoAjuda.valorEstimado,
  ),
  (
    icone: Icons.timeline_rounded,
    titulo: 'Acompanhe cada etapa',
    texto:
        'Use "Mudar status" para levar a OS de Pendente até Concluída. '
        'Cada mudança fica registrada no histórico.',
    saibaMais: TopicoAjuda.statusOs,
  ),
  (
    icone: Icons.receipt_long_outlined,
    titulo: 'Monte o orçamento',
    texto:
        'Adicione peças e serviços e dê desconto em reais ou em '
        'porcentagem. O total é calculado sozinho.',
    saibaMais: TopicoAjuda.orcamento,
  ),
  (
    icone: Icons.send_outlined,
    titulo: 'Envie ao cliente',
    texto:
        'Em "Enviar OS", gere o PDF para imprimir ou compartilhar, ou abra '
        'o WhatsApp do cliente com a mensagem pronta.',
    saibaMais: null,
  ),
  (
    icone: Icons.dashboard_outlined,
    titulo: 'Veja o dia de relance',
    texto:
        'Na Início, "Hoje na bancada" mostra o que está pendente, em '
        'conserto e pronto para retirar. Na dúvida, toque no "i" das telas.',
    saibaMais: TopicoAjuda.bancada,
  ),
];

/// Tutorial em passos. Aparece no primeiro acesso e pode ser revisto
/// em Ajustes → "Como usar o GeraOS".
class TutorialPage extends ConsumerStatefulWidget {
  const TutorialPage({super.key});

  @override
  ConsumerState<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends ConsumerState<TutorialPage> {
  final _paginas = PageController();
  int _atual = 0;

  bool get _ultimo => _atual == passosTutorial.length - 1;

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  void _irPara(int passo) {
    _paginas.animateToPage(
      passo,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  /// Marca como visto e volta: para a tela anterior, se veio dos Ajustes,
  /// ou para a Início, se é o primeiro acesso.
  Future<void> _concluir() async {
    final router = GoRouter.of(context);
    await ref.read(tutorialVistoProvider.notifier).concluir();
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(Rotas.paginaInicial);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 8, 12, 0),
                    child: TextButton(
                      onPressed: _concluir,
                      child: Text(_ultimo ? 'Fechar' : 'Pular'),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _paginas,
                    itemCount: passosTutorial.length,
                    onPageChanged: (passo) => setState(() => _atual = passo),
                    itemBuilder: (context, passo) =>
                        _Passo(passosTutorial[passo]),
                  ),
                ),
                Semantics(
                  label: 'Passo ${_atual + 1} de ${passosTutorial.length}',
                  excludeSemantics: true,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < passosTutorial.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _atual ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _atual
                                ? tema.colorScheme.primary
                                : tema.colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                  child: Row(
                    children: [
                      if (_atual > 0)
                        TextButton(
                          onPressed: () => _irPara(_atual - 1),
                          child: const Text('Voltar'),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _ultimo
                            ? _concluir
                            : () => _irPara(_atual + 1),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(140, 48),
                        ),
                        child: Text(_ultimo ? 'Começar' : 'Próximo'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O conteúdo de um passo: ícone, título, texto e o "Saiba mais".
class _Passo extends StatelessWidget {
  const _Passo(this.passo);

  final PassoTutorial passo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final saibaMais = passo.saibaMais;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              passo.icone,
              size: 56,
              color: tema.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 32),
          Text(
            passo.titulo,
            textAlign: TextAlign.center,
            style: tema.textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Text(
            passo.texto,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyLarge?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          if (saibaMais != null) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => mostrarAjuda(context, saibaMais),
              icon: const Icon(Icons.info_outline_rounded),
              label: const Text('Saiba mais'),
            ),
          ],
        ],
      ),
    );
  }
}
