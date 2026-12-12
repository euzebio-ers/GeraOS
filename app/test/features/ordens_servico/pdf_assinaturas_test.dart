import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/ordens_servico/domain/assinatura_os.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/ordens_servico/pdf/gerar_pdf_os.dart';
import 'package:geraos/features/ordens_servico/pdf/tipo_documento_os.dart';
import 'package:geraos/features/organizacao/domain/dados_empresa.dart';

const _tracos = 'M100 200 L180 120 L260 210 L340 110 L420 200';

AssinaturaOs _assinatura(
  MomentoAssinatura momento, {
  bool? aprovado,
  String? tracos = _tracos,
}) => AssinaturaOs(
  momento: momento,
  aprovado: aprovado,
  nome: 'Roberto Alves',
  tracos: tracos,
  origem: 'balcao',
  assinadoEm: DateTime(2026, 12, 12, 19, 43),
);

OsDetalhe _os(StatusOs status, {List<AssinaturaOs> assinaturas = const []}) =>
    OsDetalhe(
      id: 'os-1',
      numero: 2,
      status: status,
      equipamento: 'Galaxy A54',
      descricaoProblema: 'Não carrega.',
      valorTotal: 220,
      criadoEm: DateTime(2026, 12, 10, 9, 30),
      cliente: const ClienteDaOs(id: 'c1', nome: 'Roberto Alves'),
      assinaturas: assinaturas,
    );

const _empresa = DadosEmpresa(nome: 'TecFix Assistência');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Cada documento usa a assinatura do seu momento', () {
    final os = _os(
      StatusOs.pronta,
      assinaturas: [
        _assinatura(MomentoAssinatura.aprovacao, aprovado: false, tracos: null),
        _assinatura(MomentoAssinatura.entrada),
        _assinatura(MomentoAssinatura.entrega),
      ],
    );

    expect(
      assinaturaDoDocumento(os, TipoDocumentoOs.comprovanteEntrada)?.momento,
      MomentoAssinatura.entrada,
    );
    expect(
      assinaturaDoDocumento(os, TipoDocumentoOs.laudoEntrega)?.momento,
      MomentoAssinatura.entrega,
    );
    expect(assinaturaDoDocumento(os, TipoDocumentoOs.cancelada), isNull);
    expect(
      assinaturaDoDocumento(_os(StatusOs.pronta), TipoDocumentoOs.laudoEntrega),
      isNull,
    );
  });

  test('Os traços viram um SVG na escala do quadro', () {
    final svg = svgDaAssinatura(_tracos);

    expect(svg, contains('viewBox="0 0 1000 300"'));
    expect(svg, contains('d="$_tracos"'));
  });

  test('O laudo assinado sai com os desenhos das assinaturas', () async {
    final semAssinaturas = await gerarPdfOs(
      os: _os(StatusOs.pronta),
      empresa: _empresa,
      geradoEm: DateTime(2026, 12, 12, 20),
    );
    final assinado = await gerarPdfOs(
      os: _os(
        StatusOs.pronta,
        assinaturas: [_assinatura(MomentoAssinatura.entrega)],
      ),
      empresa: _empresa,
      geradoEm: DateTime(2026, 12, 12, 20),
      assinaturaEquipe: _tracos,
      nomeResponsavel: 'Rafael Moura',
    );

    expect(String.fromCharCodes(assinado.take(5)), '%PDF-');
    expect(assinado.length, greaterThan(semAssinaturas.length));
  });
}
