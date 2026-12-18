import 'package:flutter/widgets.dart';

import '../layout/larguras.dart';

/// Onde o aviso (SnackBar) aparece. No celular, o lugar padrão. Em tela
/// larga, estreito e centralizado, em vez de ocupar a largura toda.
/// [acima] sobe o aviso, para não cobrir botões que o Scaffold não conhece.
EdgeInsets? margemDoAviso(BuildContext context, {double acima = 0}) {
  final largura = MediaQuery.sizeOf(context).width;
  if (largura < Larguras.menuLateral) {
    return acima == 0 ? null : EdgeInsets.fromLTRB(16, 0, 16, 16 + acima);
  }
  final lado = ((largura - 480) / 2).clamp(16.0, largura);
  return EdgeInsets.fromLTRB(lado, 0, lado, 16 + acima);
}
