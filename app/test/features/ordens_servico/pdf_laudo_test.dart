import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/ordens_servico/pdf/gerar_pdf_os.dart';
import 'package:geraos/features/ordens_servico/pdf/tipo_documento_os.dart';
import 'package:geraos/features/organizacao/domain/dados_empresa.dart';

OsDetalhe _os(
  StatusOs status, {
  String? numeroSerie = 'R9XX905K9KR',
  String? estadoEntrada = 'Risco na traseira; tela sem trincas.',
  String? diagnostico = 'Conector de carga oxidado.',
  String? servicoRealizado = 'Troca do conector de carga e teste.',
  DateTime? entregueEm,
}) => OsDetalhe(
  id: 'os-1',
  numero: 127,
  status: status,
  equipamento: 'Galaxy A05',
  descricaoProblema: 'Não carrega.',
  acessorios: 'Capinha',
  numeroSerie: numeroSerie,
  estadoEntrada: estadoEntrada,
  diagnostico: diagnostico,
  servicoRealizado: servicoRealizado,
  valorTotal: 120,
  previsaoEntrega: DateTime(2026, 12, 15),
  criadoEm: DateTime(2026, 12, 11, 9, 30),
  entregueEm: entregueEm,
  cliente: const ClienteDaOs(
    id: 'c1',
    nome: 'Paula Reis',
    telefone: '+5571984550912',
  ),
  itens: const [
    ItemOs(
      id: 'i1',
      tipo: 'peca',
      descricao: 'Conector de carga',
      quantidade: 1,
      valorUnitario: 60,
    ),
    ItemOs(
      id: 'i2',
      tipo: 'servico',
      descricao: 'Mão de obra',
      quantidade: 1,
      valorUnitario: 60,
    ),
  ],
);

const _empresa = DadosEmpresa(
  nome: 'TecFix Assistência',
  documento: '12345678000199',
  telefone: '+557132341180',
  endereco: 'Rua das Flores, 120, Centro, Salvador - BA',
  termosGarantia: 'Garantia de 90 dias para o serviço executado.',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('O documento muda conforme a etapa da OS', () {
    TipoDocumentoOs tipo(StatusOs status) => TipoDocumentoOs.daOs(_os(status));

    expect(tipo(StatusOs.aberta), TipoDocumentoOs.comprovanteEntrada);
    expect(tipo(StatusOs.emAnalise), TipoDocumentoOs.comprovanteEntrada);
    expect(
      tipo(StatusOs.aguardandoAprovacao),
      TipoDocumentoOs.comprovanteEntrada,
    );
    expect(tipo(StatusOs.emAndamento), TipoDocumentoOs.comprovanteEntrada);
    expect(tipo(StatusOs.pronta), TipoDocumentoOs.laudoEntrega);
    expect(tipo(StatusOs.entregue), TipoDocumentoOs.laudoEntrega);
    expect(tipo(StatusOs.cancelada), TipoDocumentoOs.cancelada);
  });

  test('O nome do arquivo diz qual é o documento', () {
    expect(
      TipoDocumentoOs.comprovanteEntrada.nomeArquivo(127),
      'Comprovante-0127.pdf',
    );
    expect(TipoDocumentoOs.laudoEntrega.nomeArquivo(127), 'Laudo-0127.pdf');
    expect(TipoDocumentoOs.cancelada.nomeArquivo(127), 'OS-0127.pdf');
  });

  test('O comprovante de entrada é gerado', () async {
    final bytes = await gerarPdfOs(
      os: _os(StatusOs.aberta, diagnostico: null, servicoRealizado: null),
      empresa: _empresa,
      geradoEm: DateTime(2026, 12, 11, 9, 35),
    );

    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('O laudo de entrega é gerado, com ou sem os campos novos', () async {
    final completo = await gerarPdfOs(
      os: _os(StatusOs.entregue, entregueEm: DateTime(2026, 12, 14, 16)),
      empresa: _empresa,
      geradoEm: DateTime(2026, 12, 14, 16, 5),
    );
    final semLaudo = await gerarPdfOs(
      os: _os(
        StatusOs.pronta,
        numeroSerie: null,
        estadoEntrada: null,
        diagnostico: null,
        servicoRealizado: null,
      ),
      empresa: const DadosEmpresa(nome: 'TecFix Assistência'),
    );

    expect(String.fromCharCodes(completo.take(5)), '%PDF-');
    expect(String.fromCharCodes(semLaudo.take(5)), '%PDF-');
  });

  test('Textos longos continuam na página seguinte', () async {
    final curto = await gerarPdfOs(
      os: _os(StatusOs.pronta),
      empresa: _empresa,
      geradoEm: DateTime(2026, 12, 14, 16, 5),
    );
    final longo = await gerarPdfOs(
      os: _os(
        StatusOs.pronta,
        estadoEntrada: 'Risco na traseira. ' * 50,
        diagnostico: 'Conector oxidado e trilha da placa rompida. ' * 45,
        servicoRealizado: 'Troca do conector e reparo da trilha. ' * 52,
      ),
      empresa: _empresa.copiaComTermos('Garantia de 90 dias. ' * 60),
      geradoEm: DateTime(2026, 12, 14, 16, 5),
    );

    expect(String.fromCharCodes(longo.take(5)), '%PDF-');
    expect(longo.length, greaterThan(curto.length));
  });
}

extension on DadosEmpresa {
  DadosEmpresa copiaComTermos(String termos) => DadosEmpresa(
    nome: nome,
    documento: documento,
    telefone: telefone,
    endereco: endereco,
    termosGarantia: termos,
  );
}
