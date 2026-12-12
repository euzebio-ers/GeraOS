import 'package:flutter/material.dart';

import '../../../../core/validation/validadores.dart';
import '../../../../core/widgets/quadro_assinatura.dart';
import '../../domain/assinatura_os.dart';
import '../../pdf/tipo_documento_os.dart';

/// O nome e o desenho que o cliente deixou no balcão.
typedef AssinaturaColetada = ({String nome, String tracos});

/// Tela cheia em que o cliente assina no celular ou tablet da loja.
Future<AssinaturaColetada?> pedirAssinaturaNoBalcao(
  BuildContext context, {
  required MomentoAssinatura momento,
  required String nomeCliente,
}) {
  return showDialog<AssinaturaColetada>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      child: _AssinarNoBalcao(momento: momento, nomeCliente: nomeCliente),
    ),
  );
}

class _AssinarNoBalcao extends StatefulWidget {
  const _AssinarNoBalcao({required this.momento, required this.nomeCliente});

  final MomentoAssinatura momento;
  final String nomeCliente;

  @override
  State<_AssinarNoBalcao> createState() => _AssinarNoBalcaoState();
}

class _AssinarNoBalcaoState extends State<_AssinarNoBalcao> {
  final _formKey = GlobalKey<FormState>();
  late final _nome = TextEditingController(text: widget.nomeCliente);
  final _assinatura = ControleAssinatura();

  bool _concordo = false;
  String? _erro;

  bool get _entrada => widget.momento == MomentoAssinatura.entrada;

  @override
  void dispose() {
    _nome.dispose();
    _assinatura.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (!_formKey.currentState!.validate()) return;
    final tracos = _assinatura.comoTexto;
    if (tracos == null) {
      setState(() => _erro = 'Peça para o cliente assinar no quadro.');
      return;
    }
    if (!_concordo) {
      setState(() => _erro = 'O cliente precisa marcar que leu e concorda.');
      return;
    }
    Navigator.of(context).pop((nome: _nome.text.trim(), tracos: tracos));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final declaracao = _entrada
        ? TipoDocumentoOs.comprovanteEntrada.declaracao
        : TipoDocumentoOs.laudoEntrega.declaracao;

    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(
          _entrada ? 'Assinatura da entrada' : 'Assinatura da entrega',
        ),
      ),
      body: Form(
        key: _formKey,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(declaracao),
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _nome,
                  decoration: const InputDecoration(
                    labelText: 'Nome de quem assina',
                  ),
                  textCapitalization: TextCapitalization.words,
                  validator: Validadores.nome,
                ),
                const SizedBox(height: 16),
                Text('Assinatura do cliente', style: tema.textTheme.titleSmall),
                const SizedBox(height: 8),
                QuadroAssinatura(controle: _assinatura),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _assinatura.limpar,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Limpar'),
                  ),
                ),
                CheckboxListTile(
                  value: _concordo,
                  onChanged: (valor) =>
                      setState(() => _concordo = valor ?? false),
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
                  onPressed: _confirmar,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Confirmar assinatura'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
