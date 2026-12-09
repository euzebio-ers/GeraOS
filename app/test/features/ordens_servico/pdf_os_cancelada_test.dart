import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/features/ordens_servico/domain/os_detalhe.dart';
import 'package:geraos/features/ordens_servico/domain/status_os.dart';
import 'package:geraos/features/ordens_servico/pdf/gerar_pdf_os.dart';
import 'package:geraos/features/organizacao/domain/dados_empresa.dart';

OsDetalhe _os(StatusOs status) => OsDetalhe(
  id: 'os-3',
  numero: 129,
  status: status,
  equipamento: 'Galaxy A54',
  descricaoProblema: 'Não carrega',
  criadoEm: DateTime(2026, 11, 5, 9),
  cliente: const ClienteDaOs(id: 'c3', nome: 'Roberto Alves'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('O PDF da OS cancelada é gerado com a marca d\'água', () async {
    const empresa = DadosEmpresa(nome: 'TecFix Assistência');
    final geradoEm = DateTime(2026, 11, 5, 10, 32);

    final normal = await gerarPdfOs(
      os: _os(StatusOs.emAndamento),
      empresa: empresa,
      geradoEm: geradoEm,
    );
    final cancelada = await gerarPdfOs(
      os: _os(StatusOs.cancelada),
      empresa: empresa,
      geradoEm: geradoEm,
    );

    expect(String.fromCharCodes(cancelada.take(5)), '%PDF-');
    // A marca d'água acrescenta conteúdo à página.
    expect(cancelada.length, greaterThan(normal.length));
  });
}
