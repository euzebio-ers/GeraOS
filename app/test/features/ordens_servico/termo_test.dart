import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/ordens_servico/domain/assinatura_os.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/ordens_servico/domain/termo_responsabilidade.dart';
import 'package:geraos/features/ordens_servico/pdf/gerar_pdf_os.dart';
import 'package:geraos/features/organizacao/domain/dados_empresa.dart';

const _empresa = DadosEmpresa(
  nome: 'TecFix Assistência',
  documento: '12345678000199',
  telefone: '+557132341180',
);

OsDetalhe _os({
  bool comTermo = false,
  List<AssinaturaOs> assinaturas = const [],
}) => OsDetalhe(
  id: 'os-1',
  numero: 3,
  status: StatusOs.emAndamento,
  equipamento: 'Notebook Lenovo',
  descricaoProblema: 'Muito lento.',
  valorTotal: 250,
  criadoEm: DateTime(2026, 12, 10, 9, 0),
  cliente: ClienteDaOs(
    id: 'c1',
    nome: 'Paulo Sérgio Dias',
    termoNome: comTermo ? 'Paulo Sérgio Dias' : null,
    termoAssinatura: comTermo ? 'M100 200 L180 120 L260 210 L340 110' : null,
    termoAssinadoEm: comTermo ? DateTime(2026, 12, 10, 9, 5) : null,
  ),
  itens: const [
    ItemOs(
      id: 'i1',
      tipo: 'peca',
      descricao: 'SSD 480 GB',
      quantidade: 1,
      valorUnitario: 250,
    ),
  ],
  assinaturas: assinaturas,
);

final _aceite = AssinaturaOs(
  momento: MomentoAssinatura.aprovacao,
  aprovado: true,
  nome: 'Paulo Sérgio Dias',
  origem: 'link',
  porTermo: true,
  assinadoEm: DateTime(2026, 12, 11, 14, 32),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('O termo traz a loja, o cliente e o aceite pelo link', () {
    final texto = textoTermo(
      empresa: _empresa,
      cliente: 'Paulo Sérgio Dias',
      telefone: '+5571984550912',
      data: DateTime(2026, 12, 10),
    );

    expect(texto, contains('TecFix Assistência'));
    expect(texto, contains('CNPJ 12.345.678/0001-99'));
    expect(texto, contains('Cliente: Paulo Sérgio Dias'));
    expect(texto, contains('devolvido sem custo'));
    expect(texto, contains('link de uso único'));
    expect(texto, endsWith('10/12/2026.'));
  });

  test('A resposta pelo link sem desenho vem marcada como aceite', () {
    final assinatura = AssinaturaOs.deJson({
      'momento': 'aprovacao',
      'aprovado': true,
      'nome': 'Paulo Sérgio Dias',
      'tracos': null,
      'origem': 'link',
      'por_termo': true,
      'assinado_em': '2026-12-11T17:32:00Z',
    });

    expect(assinatura.porTermo, isTrue);
    expect(assinatura.tracos, isNull);
  });

  test('O PDF registra a aprovação com aceite eletrônico', () {
    expect(textoAprovacao(_os()), isNull);
    expect(
      textoAprovacao(_os(comTermo: true, assinaturas: [_aceite])),
      allOf(contains('Paulo Sérgio Dias'), contains('aceite eletrônico')),
    );
  });

  test('O comprovante usa a assinatura do termo', () async {
    final semTermo = await gerarPdfOs(
      os: _os(),
      empresa: _empresa,
      geradoEm: DateTime(2026, 12, 11, 15),
    );
    final comTermo = await gerarPdfOs(
      os: _os(comTermo: true, assinaturas: [_aceite]),
      empresa: _empresa,
      geradoEm: DateTime(2026, 12, 11, 15),
    );

    expect(String.fromCharCodes(comTermo.take(5)), '%PDF-');
    expect(comTermo.length, greaterThan(semTermo.length));
  });
}
