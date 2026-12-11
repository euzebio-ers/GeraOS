import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Campo de texto com lista de sugestões que também funciona pelo teclado:
/// seta para baixo e para cima mudam a sugestão destacada, Enter escolhe a
/// destacada (a primeira, no começo) e Esc fecha a lista. O Tab nunca
/// escolhe: só muda de campo, com o texto como está.
class CampoAutocompletar<T extends Object> extends StatefulWidget {
  const CampoAutocompletar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.opcoes,
    required this.textoDaOpcao,
    required this.construirOpcao,
    required this.aoEscolher,
    this.decoration = const InputDecoration(),
    this.validator,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.enabled = true,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// As sugestões para o texto digitado. Vazio fecha a lista.
  final FutureOr<Iterable<T>> Function(String texto) opcoes;

  /// O texto que vai para o campo quando a sugestão é escolhida.
  final String Function(T opcao) textoDaOpcao;

  /// Como cada sugestão aparece na lista.
  final Widget Function(BuildContext context, T opcao, bool destacada)
  construirOpcao;

  final void Function(T opcao) aoEscolher;
  final InputDecoration decoration;
  final FormFieldValidator<String>? validator;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool enabled;

  @override
  State<CampoAutocompletar<T>> createState() => _CampoAutocompletarState<T>();
}

class _CampoAutocompletarState<T extends Object>
    extends State<CampoAutocompletar<T>> {
  bool _temOpcoes = false;
  bool _fechadaPeloUsuario = false;
  String? _textoEscolhido;

  Future<Iterable<T>> _buscar(TextEditingValue valor) async {
    _fechadaPeloUsuario = false;
    final encontradas = (await widget.opcoes(valor.text)).toList();
    _temOpcoes = encontradas.isNotEmpty;
    return encontradas;
  }

  /// Há uma lista na tela esperando uma escolha.
  bool get _listaAberta =>
      widget.focusNode.hasFocus &&
      _temOpcoes &&
      !_fechadaPeloUsuario &&
      widget.controller.text != _textoEscolhido;

  KeyEventResult _aoTeclar(KeyEvent evento, VoidCallback escolher) {
    if (evento is! KeyDownEvent) return KeyEventResult.ignored;

    final tecla = evento.logicalKey;
    if (tecla == LogicalKeyboardKey.escape) {
      _fechadaPeloUsuario = true;
      return KeyEventResult.ignored;
    }

    final ehEnter =
        tecla == LogicalKeyboardKey.enter ||
        tecla == LogicalKeyboardKey.numpadEnter;
    if (ehEnter && _listaAberta) {
      escolher();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<T>(
      textEditingController: widget.controller,
      focusNode: widget.focusNode,
      optionsBuilder: _buscar,
      displayStringForOption: widget.textoDaOpcao,
      onSelected: (opcao) {
        _textoEscolhido = widget.textoDaOpcao(opcao);
        widget.aoEscolher(opcao);
      },
      fieldViewBuilder: (context, controlador, foco, aoEnviar) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, evento) => _aoTeclar(evento, aoEnviar),
        child: TextFormField(
          controller: controlador,
          focusNode: foco,
          decoration: widget.decoration,
          textCapitalization: widget.textCapitalization,
          textInputAction: widget.textInputAction,
          validator: widget.validator,
          enabled: widget.enabled,
          onFieldSubmitted: (_) {
            if (_listaAberta) aoEnviar();
          },
        ),
      ),
      optionsViewBuilder: (context, aoEscolher, opcoes) => _ListaDeOpcoes<T>(
        opcoes: opcoes.toList(),
        aoEscolher: aoEscolher,
        construirOpcao: widget.construirOpcao,
      ),
    );
  }
}

/// A lista que aparece abaixo do campo, com a sugestão destacada.
/// Rola sozinha para a sugestão destacada aparecer inteira.
class _ListaDeOpcoes<T extends Object> extends StatelessWidget {
  const _ListaDeOpcoes({
    required this.opcoes,
    required this.aoEscolher,
    required this.construirOpcao,
  });

  final List<T> opcoes;
  final AutocompleteOnSelected<T> aoEscolher;
  final Widget Function(BuildContext context, T opcao, bool destacada)
  construirOpcao;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final destacada = AutocompleteHighlightedOption.of(context);
    final largura = MediaQuery.sizeOf(context).width - 40;

    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: 224,
            maxWidth: largura > 600 ? 600 : largura,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < opcoes.length; i++)
                  Builder(
                    builder: (itemContext) {
                      final ativa = i == destacada;
                      if (ativa) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!itemContext.mounted) return;
                          // Um rola só para baixo e o outro só para cima.
                          unawaited(
                            Scrollable.ensureVisible(
                              itemContext,
                              duration: const Duration(milliseconds: 100),
                              alignmentPolicy: ScrollPositionAlignmentPolicy
                                  .keepVisibleAtEnd,
                            ),
                          );
                          unawaited(
                            Scrollable.ensureVisible(
                              itemContext,
                              duration: const Duration(milliseconds: 100),
                              alignmentPolicy: ScrollPositionAlignmentPolicy
                                  .keepVisibleAtStart,
                            ),
                          );
                        });
                      }
                      return Material(
                        color: ativa
                            ? cores.primaryContainer
                            : Colors.transparent,
                        child: InkWell(
                          onTap: () => aoEscolher(opcoes[i]),
                          child: construirOpcao(itemContext, opcoes[i], ativa),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
