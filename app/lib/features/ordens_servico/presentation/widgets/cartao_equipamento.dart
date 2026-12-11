import 'package:flutter/material.dart';

import '../../domain/campo_laudo.dart';
import '../../domain/os_detalhe.dart';
import 'dialogo_texto.dart';

/// Abre a janela para editar um campo do laudo. Devolve o texto digitado
/// (vazio apaga o campo) ou `null` se a pessoa cancelar.
Future<String?> pedirCampoLaudo(
  BuildContext context,
  CampoLaudo campo, {
  String? inicial,
}) {
  return pedirTexto(
    context,
    titulo: campo.titulo,
    rotulo: campo.rotulo,
    ajuda: campo.ajuda,
    inicial: inicial,
    minLinhas: campo.umaLinha ? 1 : 3,
    maximoCaracteres: campo.maximoCaracteres,
    validador: campo.validar,
    maiusculas: campo.umaLinha,
  );
}

/// O aparelho no detalhe da OS, na ordem do laudo: como identificar,
/// o que o cliente relatou, como chegou, o diagnóstico e o serviço feito.
class CartaoEquipamento extends StatelessWidget {
  const CartaoEquipamento({
    super.key,
    required this.os,
    this.aoEditarDiagnostico,
    this.aoEditarCampo,
    this.aoAlterarGarantia,
  });

  final OsDetalhe os;

  /// Os três ficam `null` quando a OS não aceita mais mudanças:
  /// aí os lápis somem e a chave da garantia fica travada.
  final VoidCallback? aoEditarDiagnostico;
  final ValueChanged<CampoLaudo>? aoEditarCampo;
  final ValueChanged<bool>? aoAlterarGarantia;

  VoidCallback? _editar(CampoLaudo campo) {
    final editar = aoEditarCampo;
    return editar == null ? null : () => editar(campo);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final editavel = aoEditarCampo != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Rotulo('Equipamento'),
            Text(os.equipamento, style: tema.textTheme.titleMedium),
            _Secao(
              titulo: 'Nº de série / IMEI',
              valor: os.numeroSerie,
              vazio: 'Não informado.',
              dica: 'Editar número de série',
              aoEditar: _editar(CampoLaudo.numeroSerie),
            ),
            _Secao(titulo: 'Defeito relatado', valor: os.descricaoProblema),
            _Secao(
              titulo: 'Estado na chegada',
              valor: os.estadoEntrada,
              vazio: 'Não registrado.',
              dica: 'Editar estado na chegada',
              aoEditar: _editar(CampoLaudo.estadoEntrada),
            ),
            _Secao(
              titulo: 'Diagnóstico',
              valor: os.diagnostico,
              vazio: 'Ainda sem diagnóstico.',
              dica: 'Editar diagnóstico',
              aoEditar: aoEditarDiagnostico,
            ),
            _Secao(
              titulo: 'Serviço realizado',
              valor: os.servicoRealizado,
              vazio: editavel
                  ? 'Preencha ao terminar o serviço.'
                  : 'Não registrado.',
              dica: 'Editar serviço realizado',
              aoEditar: _editar(CampoLaudo.servicoRealizado),
            ),
            if (os.acessorios != null)
              _Secao(titulo: 'Acessórios deixados', valor: os.acessorios),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Com garantia'),
              subtitle: Text(
                os.temGarantia
                    ? 'Os termos de garantia saem no PDF.'
                    : 'O PDF mostra "Sem garantia".',
              ),
              value: os.temGarantia,
              onChanged: aoAlterarGarantia,
            ),
          ],
        ),
      ),
    );
  }
}

/// Um trecho do cartão: o título, o lápis (se dá para editar) e o texto.
class _Secao extends StatelessWidget {
  const _Secao({
    required this.titulo,
    required this.valor,
    this.vazio,
    this.dica,
    this.aoEditar,
  });

  final String titulo;
  final String? valor;

  /// O que aparece, em itálico, quando o campo está vazio.
  final String? vazio;

  /// Texto do lápis para leitores de tela: "Editar diagnóstico".
  final String? dica;
  final VoidCallback? aoEditar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final texto = valor;
    final semValor = vazio;

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _Rotulo(titulo)),
              if (aoEditar != null)
                IconButton(
                  tooltip: dica,
                  visualDensity: VisualDensity.compact,
                  onPressed: aoEditar,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
            ],
          ),
          if (texto != null)
            Text(texto)
          else if (semValor != null)
            Text(
              semValor,
              style: tema.textTheme.bodyMedium?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
        ],
      ),
    );
  }
}

/// Título pequeno em maiúsculas: "EQUIPAMENTO", "DIAGNÓSTICO".
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        texto.toUpperCase(),
        style: tema.textTheme.labelMedium?.copyWith(
          color: tema.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
