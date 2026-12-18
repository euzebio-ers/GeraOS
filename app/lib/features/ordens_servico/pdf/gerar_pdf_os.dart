import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/formatting/datas.dart';
import '../../../core/formatting/documento.dart';
import '../../../core/formatting/moeda.dart';
import '../../../core/formatting/telefone.dart';
import '../../organizacao/domain/dados_empresa.dart';
import '../domain/assinatura_os.dart';
import '../domain/formatos_os.dart';
import '../domain/os_detalhe.dart';
import 'tipo_documento_os.dart';

/// As fontes do GeraOS, as mesmas do app, embutidas no PDF.
class _Fontes {
  const _Fontes({
    required this.regular,
    required this.negrito,
    required this.extraNegrito,
    required this.mono,
  });

  final pw.Font regular;
  final pw.Font negrito;
  final pw.Font extraNegrito;
  final pw.Font mono;
}

/// Carregadas uma vez só e reaproveitadas nos próximos PDFs.
Future<_Fontes>? _fontes;

Future<_Fontes> _carregarFontes() => _fontes ??= () async {
  Future<pw.Font> carregar(String arquivo) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/$arquivo.ttf'));

  return _Fontes(
    regular: await carregar('Manrope-Regular'),
    negrito: await carregar('Manrope-Bold'),
    extraNegrito: await carregar('Manrope-ExtraBold'),
    mono: await carregar('JetBrainsMono-SemiBold'),
  );
}();

final _verde = PdfColor.fromHex('#0B7A62');
final _cinza = PdfColor.fromHex('#5F676C');
final _linha = PdfColor.fromHex('#D9DCD6');
final _fundo = PdfColor.fromHex('#F4F6F3');

/// Gera o PDF da OS. O documento muda conforme a etapa (veja
/// [TipoDocumentoOs]): comprovante de entrada enquanto a OS está em
/// aberto, laudo técnico quando o serviço termina.
Future<Uint8List> gerarPdfOs({
  required OsDetalhe os,
  required DadosEmpresa empresa,
  PdfPageFormat formato = PdfPageFormat.a4,
  DateTime? geradoEm,
  String? assinaturaEquipe,
  String? nomeResponsavel,
}) async {
  final fontes = await _carregarFontes();
  final tipo = TipoDocumentoOs.daOs(os);
  final quando = geradoEm ?? DateTime.now();
  final pequeno = pw.TextStyle(fontSize: 8, color: _cinza);
  final numero = formatarNumeroOs(os.numero);

  final documento = pw.Document(
    title: '${tipo.titulo} · OS $numero',
    author: empresa.nome,
    creator: 'GeraOS',
  );

  documento.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: formato,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 28),
        buildBackground: tipo == TipoDocumentoOs.cancelada
            ? (contexto) => _marcaDagua(fontes)
            : null,
        theme: pw.ThemeData.withFont(
          base: fontes.regular,
          bold: fontes.negrito,
        ),
      ),
      // Da segunda página em diante, uma linha lembra de qual OS é.
      header: (contexto) => contexto.pageNumber == 1
          ? pw.SizedBox()
          : pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 12),
              padding: const pw.EdgeInsets.only(bottom: 4),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: _linha, width: 0.7),
                ),
              ),
              child: pw.Text(
                '${empresa.nome}  ·  ${tipo.titulo}  ·  OS $numero',
                style: pequeno,
              ),
            ),
      footer: (contexto) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                'OS $numero  ·  Gerado pelo GeraOS em '
                '${dataHoraCompleta(quando)}',
                style: pequeno,
              ),
            ),
            pw.Text(
              'Página ${contexto.pageNumber} de ${contexto.pagesCount}',
              style: pequeno,
            ),
          ],
        ),
      ),
      build: (contexto) => [
        _cabecalho(os, empresa, tipo, fontes),
        ..._secao('Cliente', [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(flex: 3, child: _campo('Nome', os.cliente.nome)),
              pw.Expanded(
                flex: 2,
                child: _campo('Telefone', switch (os.cliente.telefone) {
                  final String telefone => formatarTelefone(telefone),
                  null => '—',
                }),
              ),
              pw.Expanded(
                flex: 3,
                child: _campo('E-mail', os.cliente.email ?? '—'),
              ),
            ],
          ),
        ]),
        ..._secao('Aparelho', [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 5,
                child: _campo('Marca e modelo', os.equipamento),
              ),
              pw.Expanded(
                flex: 3,
                child: _campo(
                  'Nº de série / IMEI',
                  os.numeroSerie ?? '—',
                  fonte: os.numeroSerie == null ? null : fontes.mono,
                ),
              ),
            ],
          ),
          ..._texto('Acessórios deixados', os.acessorios ?? 'Nenhum.'),
          ..._texto('Estado na chegada', os.estadoEntrada ?? 'Não registrado.'),
        ]),
        ..._secao(tipo.secaoAtendimento, [
          ..._texto('Defeito relatado pelo cliente', os.descricaoProblema),
          if (os.diagnostico != null)
            ..._texto('Diagnóstico', os.diagnostico!)
          else if (tipo != TipoDocumentoOs.comprovanteEntrada)
            ..._texto('Diagnóstico', 'Não registrado.'),
          if (tipo == TipoDocumentoOs.laudoEntrega)
            ..._texto(
              'Serviço realizado',
              os.servicoRealizado ?? 'Não registrado.',
            ),
        ]),
        ..._secao(tipo.secaoValores, [
          if (os.itens.isEmpty)
            pw.Text(
              'A orçar.',
              style: pw.TextStyle(fontSize: 10, color: _cinza),
            )
          else ...[
            _tabelaItens(os),
            pw.SizedBox(height: 8),
            _totais(os),
            if (textoAprovacao(os) case final aprovacao?) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                aprovacao,
                style: pw.TextStyle(fontSize: 8, color: _cinza),
              ),
            ],
          ],
        ]),
        ..._secao('Garantia', [
          pw.Text(
            !os.temGarantia
                ? 'Sem garantia.'
                : empresa.termosGarantia ?? 'Com garantia.',
            style: pw.TextStyle(fontSize: 8.5, color: _cinza),
          ),
        ]),
        _assinaturas(
          os,
          empresa,
          tipo,
          assinaturaEquipe: assinaturaEquipe,
          nomeResponsavel: nomeResponsavel,
        ),
      ],
    ),
  );

  return documento.save();
}

/// Faixa diagonal "CANCELADA" atrás do conteúdo, em todas as páginas.
pw.Widget _marcaDagua(_Fontes fontes) => pw.FullPage(
  ignoreMargins: true,
  child: pw.Center(
    child: pw.Opacity(
      opacity: 0.12,
      child: pw.Transform.rotate(
        angle: 0.6,
        child: pw.Text(
          'CANCELADA',
          style: pw.TextStyle(
            font: fontes.extraNegrito,
            fontSize: 84,
            color: PdfColors.red800,
          ),
        ),
      ),
    ),
  ),
);

pw.Widget _cabecalho(
  OsDetalhe os,
  DadosEmpresa empresa,
  TipoDocumentoOs tipo,
  _Fontes fontes,
) {
  final contatos = [
    if (empresa.documento != null) documentoComRotulo(empresa.documento!),
    if (empresa.telefone != null) formatarTelefone(empresa.telefone!),
    if (empresa.email != null) empresa.email!,
  ];
  final detalhe = pw.TextStyle(fontSize: 9, color: _cinza);
  final emAberto = tipo == TipoDocumentoOs.comprovanteEntrada;

  return pw.Container(
    padding: const pw.EdgeInsets.only(bottom: 12),
    decoration: pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _verde, width: 2)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                empresa.nome,
                style: pw.TextStyle(font: fontes.extraNegrito, fontSize: 18),
              ),
              pw.SizedBox(height: 4),
              if (contatos.isNotEmpty)
                pw.Text(contatos.join('  ·  '), style: detalhe),
              if (empresa.endereco != null)
                pw.Text(empresa.endereco!, style: detalhe),
            ],
          ),
        ),
        pw.SizedBox(width: 16),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              tipo.titulo.toUpperCase(),
              style: pw.TextStyle(
                font: fontes.negrito,
                fontSize: 8,
                color: _cinza,
                letterSpacing: 1,
              ),
            ),
            pw.Text(
              formatarNumeroOs(os.numero),
              style: pw.TextStyle(
                font: fontes.mono,
                fontSize: 22,
                color: _verde,
              ),
            ),
            pw.Text(
              'Entrada: ${dataHoraCompleta(os.criadoEm)}',
              style: detalhe,
            ),
            if (os.entregueEm != null)
              pw.Text(
                'Entrega: ${dataHoraCompleta(os.entregueEm!)}',
                style: detalhe,
              )
            else if (emAberto && os.previsaoEntrega != null)
              pw.Text(
                'Previsão: ${dataCompleta(os.previsaoEntrega!)}',
                style: detalhe,
              ),
            pw.Text('Status: ${os.status.rotulo}', style: detalhe),
          ],
        ),
      ],
    ),
  );
}

/// Título da seção em verde e maiúsculas, seguido do conteúdo.
///
/// Devolve uma lista, e não uma coluna, para o PDF poder quebrar a página
/// no meio da seção quando o texto é longo.
List<pw.Widget> _secao(String titulo, List<pw.Widget> conteudo) => [
  pw.SizedBox(height: 16),
  pw.Text(
    titulo.toUpperCase(),
    style: pw.TextStyle(
      fontWeight: pw.FontWeight.bold,
      fontSize: 8,
      color: _verde,
      letterSpacing: 1,
    ),
  ),
  pw.SizedBox(height: 6),
  ...conteudo,
];

/// Um rótulo pequeno em cinza com o valor embaixo, para valores curtos
/// que ficam lado a lado numa linha.
pw.Widget _campo(String rotulo, String valor, {pw.Font? fonte}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6, right: 8),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(rotulo, style: pw.TextStyle(fontSize: 7.5, color: _cinza)),
        pw.Text(valor, style: pw.TextStyle(fontSize: 10, font: fonte)),
      ],
    ),
  );
}

/// Rótulo e texto que podem ser longos (estado, diagnóstico, serviço):
/// soltos, e não numa coluna, para o texto poder continuar na próxima
/// página.
List<pw.Widget> _texto(String rotulo, String valor) => [
  pw.Text(rotulo, style: pw.TextStyle(fontSize: 7.5, color: _cinza)),
  pw.Text(valor, style: const pw.TextStyle(fontSize: 10)),
  pw.SizedBox(height: 6),
];

/// 1.0 → "1"; 1.5 → "1,5".
String _quantidade(double valor) => valor == valor.roundToDouble()
    ? valor.toInt().toString()
    : valor.toString().replaceAll('.', ',');

pw.Widget _tabelaItens(OsDetalhe os) {
  const alinhamentos = {
    2: pw.Alignment.centerRight,
    3: pw.Alignment.centerRight,
    4: pw.Alignment.centerRight,
  };

  return pw.TableHelper.fromTextArray(
    headers: ['Descrição', 'Tipo', 'Qtd.', 'Valor unit.', 'Total'],
    data: [
      for (final item in os.itens)
        [
          item.descricao,
          item.tipo == 'peca' ? 'Peça' : 'Serviço',
          _quantidade(item.quantidade),
          formatarMoeda(item.valorUnitario),
          item.trazidaPeloCliente ? 'do cliente' : formatarMoeda(item.total),
        ],
    ],
    border: null,
    headerStyle: pw.TextStyle(
      fontWeight: pw.FontWeight.bold,
      fontSize: 8.5,
      color: PdfColors.white,
    ),
    headerDecoration: pw.BoxDecoration(color: _verde),
    cellStyle: const pw.TextStyle(fontSize: 9),
    rowDecoration: pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _linha, width: 0.5)),
    ),
    cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    headerAlignments: alinhamentos,
    cellAlignments: alinhamentos,
    columnWidths: const {
      0: pw.FlexColumnWidth(4),
      1: pw.FlexColumnWidth(1.4),
      2: pw.FlexColumnWidth(0.9),
      3: pw.FlexColumnWidth(1.8),
      4: pw.FlexColumnWidth(1.8),
    },
  );
}

pw.Widget _totais(OsDetalhe os) {
  final subtotal = os.subtotal;

  pw.Widget linha(String rotulo, String valor, {bool destaque = false}) {
    final estilo = pw.TextStyle(
      fontSize: destaque ? 12 : 9.5,
      fontWeight: destaque ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.Expanded(child: pw.Text(rotulo, style: estilo)),
          pw.Text(valor, style: estilo),
        ],
      ),
    );
  }

  return pw.Align(
    alignment: pw.Alignment.centerRight,
    child: pw.SizedBox(
      width: 220,
      child: pw.Column(
        children: [
          if (os.desconto > 0) ...[
            linha('Subtotal', formatarMoeda(subtotal)),
            linha('Desconto', '- ${formatarMoeda(os.desconto)}'),
          ],
          pw.Divider(color: _linha, thickness: 0.7),
          linha('Total', formatarMoeda(os.valorTotal), destaque: true),
        ],
      ),
    ),
  );
}

/// A assinatura do cliente que vale para este documento: a da entrada no
/// comprovante, a da entrega no laudo. A recusa do orçamento não conta.
AssinaturaOs? assinaturaDoDocumento(OsDetalhe os, TipoDocumentoOs tipo) {
  final momento = switch (tipo) {
    TipoDocumentoOs.comprovanteEntrada => MomentoAssinatura.entrada,
    TipoDocumentoOs.laudoEntrega => MomentoAssinatura.entrega,
    TipoDocumentoOs.cancelada => null,
  };
  if (momento == null) return null;

  final assinaturas = os.assinaturas.where((a) => a.momento == momento);
  return assinaturas.isEmpty ? null : assinaturas.last;
}

/// A linha que registra a aprovação do orçamento, ou `null` se não houve.
String? textoAprovacao(OsDetalhe os) {
  final aprovacoes = os.assinaturas.where(
    (a) => a.momento == MomentoAssinatura.aprovacao && a.aprovado == true,
  );
  if (aprovacoes.isEmpty) return null;
  final aprovacao = aprovacoes.last;
  final como = aprovacao.porTermo
      ? 'pelo link, com aceite eletrônico (termo de responsabilidade)'
      : aprovacao.peloLink
      ? 'pelo link'
      : 'no balcão';
  return 'Orçamento aprovado por ${aprovacao.nome} em '
      '${dataHoraCompleta(aprovacao.assinadoEm)}, $como.';
}

/// Os traços salvos ("M10 20 L30 40 ...") como um SVG que o PDF desenha,
/// na mesma escala do quadro de assinatura (1000 x 300).
String svgDaAssinatura(String tracos) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 300">'
    '<path d="$tracos" fill="none" stroke="#1F2326" stroke-width="7" '
    'stroke-linecap="round" stroke-linejoin="round"/></svg>';

/// A declaração do cliente, a data e as duas assinaturas. É um bloco só:
/// se não couber no fim da página, vai inteiro para a próxima.
pw.Widget _assinaturas(
  OsDetalhe os,
  DadosEmpresa empresa,
  TipoDocumentoOs tipo, {
  String? assinaturaEquipe,
  String? nomeResponsavel,
}) {
  final doCliente = assinaturaDoDocumento(os, tipo);
  final cliente = os.cliente;
  final termoEm = cliente.termoAssinadoEm;
  // Sem desenho no momento, vale o desenho do termo, identificado como tal.
  final tracosTermo = tipo == TipoDocumentoOs.cancelada || termoEm == null
      ? null
      : cliente.termoAssinatura;
  final tracosCliente = doCliente?.tracos ?? tracosTermo;
  final detalheCliente = [
    if (doCliente != null)
      doCliente.porTermo
          ? 'Confirmado pelo link em '
                '${dataHoraCompleta(doCliente.assinadoEm)}'
          : 'Assinado ${doCliente.peloLink ? 'pelo link' : 'no balcão'}'
                ' em ${dataHoraCompleta(doCliente.assinadoEm)}',
    if (doCliente?.tracos == null && tracosTermo != null)
      'Assinatura do termo de responsabilidade de ${dataCompleta(termoEm!)}',
  ].join(' · ');
  final entregue = os.entregueEm;
  final String data;
  if (doCliente != null) {
    data = dataCompleta(doCliente.assinadoEm);
  } else if (tipo == TipoDocumentoOs.laudoEntrega && entregue != null) {
    data = dataCompleta(entregue);
  } else {
    data = '_____ / _____ / __________';
  }

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(height: 20),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: _fundo,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        ),
        child: pw.Text(tipo.declaracao, style: const pw.TextStyle(fontSize: 9)),
      ),
      pw.SizedBox(height: 10),
      pw.Text('Data: $data', style: const pw.TextStyle(fontSize: 9)),
      pw.SizedBox(height: 12),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: _assinatura(
              'Assinatura do cliente',
              doCliente?.nome ?? cliente.termoNome ?? cliente.nome,
              tracos: tracosCliente,
              detalhe: detalheCliente.isEmpty ? null : detalheCliente,
            ),
          ),
          pw.SizedBox(width: 32),
          pw.Expanded(
            child: _assinatura(
              'Responsável pela assistência',
              nomeResponsavel ?? empresa.nome,
              tracos: assinaturaEquipe,
            ),
          ),
        ],
      ),
    ],
  );
}

/// Uma assinatura: o desenho (quando há) sobre a linha, o nome e o papel.
/// Sem desenho, o espaço fica em branco para assinar à mão.
pw.Widget _assinatura(
  String rotulo,
  String nome, {
  String? tracos,
  String? detalhe,
}) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(
        height: 42,
        child: tracos == null
            ? null
            : pw.Align(
                alignment: pw.Alignment.bottomLeft,
                child: pw.SvgImage(svg: svgDaAssinatura(tracos), height: 42),
              ),
      ),
      pw.Divider(color: PdfColors.grey700, thickness: 0.7),
      pw.Text(nome, style: const pw.TextStyle(fontSize: 9)),
      pw.Text(rotulo, style: pw.TextStyle(fontSize: 8, color: _cinza)),
      if (detalhe != null)
        pw.Text(detalhe, style: pw.TextStyle(fontSize: 7, color: _cinza)),
    ],
  );
}
