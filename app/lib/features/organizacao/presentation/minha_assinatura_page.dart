import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/quadro_assinatura.dart';
import '../data/minha_assinatura_repository.dart';

/// Onde cada pessoa da equipe cadastra a própria assinatura. Ela vai no
/// comprovante de entrada e no laudo de entrega, no espaço da assistência.
class MinhaAssinaturaPage extends ConsumerStatefulWidget {
  const MinhaAssinaturaPage({super.key});

  @override
  ConsumerState<MinhaAssinaturaPage> createState() =>
      _MinhaAssinaturaPageState();
}

class _MinhaAssinaturaPageState extends ConsumerState<MinhaAssinaturaPage> {
  final _controle = ControleAssinatura();

  /// Assinando de novo, por cima de uma assinatura já salva.
  bool _refazendo = false;
  bool _salvando = false;
  String? _erro;

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  Future<void> _gravar(String? tracos, {required String aviso}) async {
    final mensagens = ScaffoldMessenger.of(context);
    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      await ref.read(minhaAssinaturaRepositoryProvider).salvar(tracos);
      ref.invalidate(minhaAssinaturaProvider);
      if (!mounted) return;
      _controle.limpar();
      setState(() {
        _refazendo = false;
        _salvando = false;
      });
      mensagens.showSnackBar(SnackBar(content: Text(aviso)));
    } on FalhaMinhaAssinatura catch (falha) {
      if (mounted) {
        setState(() {
          _erro = falha.mensagem;
          _salvando = false;
        });
      }
    }
  }

  Future<void> _salvar() async {
    final tracos = _controle.comoTexto;
    if (tracos == null) {
      setState(() => _erro = 'Assine no quadro antes de salvar.');
      return;
    }
    await _gravar(tracos, aviso: 'Assinatura salva.');
  }

  Future<void> _apagar() async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apagar a assinatura?'),
        content: const Text(
          'Os próximos PDFs saem com a linha em branco para assinar à mão.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirmou != true) return;
    await _gravar(null, aviso: 'Assinatura apagada.');
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final assinatura = ref.watch(minhaAssinaturaProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Minha assinatura')),
      body: assinatura.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (erro, pilha) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Não foi possível carregar a assinatura.'),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => ref.invalidate(minhaAssinaturaProvider),
                child: const Text('Tentar de novo'),
              ),
            ],
          ),
        ),
        data: (salva) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Ela aparece no comprovante de entrada e no laudo de '
                  'entrega, no espaço da assistência. Assine uma vez e o '
                  'GeraOS usa em todos os PDFs.',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                if (salva != null && !_refazendo)
                  ..._salva(salva)
                else
                  ..._quadro(podeCancelar: salva != null),
                if (_erro != null) ...[
                  const SizedBox(height: 8),
                  Text(_erro!, style: TextStyle(color: tema.colorScheme.error)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A assinatura já cadastrada, com as opções de refazer ou apagar.
  List<Widget> _salva(String tracos) => [
    Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DesenhoAssinatura(tracos: tracos),
      ),
    ),
    const SizedBox(height: 16),
    FilledButton.tonalIcon(
      onPressed: _salvando ? null : () => setState(() => _refazendo = true),
      icon: const Icon(Icons.draw_outlined),
      label: const Text('Assinar de novo'),
    ),
    const SizedBox(height: 8),
    TextButton.icon(
      onPressed: _salvando ? null : _apagar,
      icon: const Icon(Icons.delete_outline_rounded),
      label: const Text('Apagar assinatura'),
    ),
  ];

  /// O quadro para assinar pela primeira vez ou de novo.
  List<Widget> _quadro({required bool podeCancelar}) => [
    QuadroAssinatura(controle: _controle),
    Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: _salvando ? null : _controle.limpar,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Limpar'),
      ),
    ),
    const SizedBox(height: 8),
    FilledButton(
      onPressed: _salvando ? null : _salvar,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: _salvando
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Text('Salvar assinatura'),
    ),
    if (podeCancelar) ...[
      const SizedBox(height: 8),
      TextButton(
        onPressed: _salvando
            ? null
            : () {
                _controle.limpar();
                setState(() {
                  _refazendo = false;
                  _erro = null;
                });
              },
        child: const Text('Cancelar'),
      ),
    ],
  ];
}
