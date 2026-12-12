import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../organizacao/data/estado_organizacao.dart';
import '../../organizacao/data/minha_assinatura_repository.dart';
import '../data/ordens_servico_repository.dart';
import '../domain/formatos_os.dart';
import '../pdf/compartilhar_pdf.dart';
import '../pdf/gerar_pdf_os.dart';
import '../pdf/tipo_documento_os.dart';

/// Pré-visualização do PDF da OS, com os botões de imprimir e compartilhar.
class PdfOsPage extends ConsumerWidget {
  const PdfOsPage({super.key, required this.osId});

  final String osId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final os = ref.watch(detalheOsProvider(osId));
    final empresa = ref.watch(dadosEmpresaProvider);
    final detalhe = os.value;
    final dados = empresa.value;
    final minhaAssinatura = ref.watch(minhaAssinaturaProvider);
    final responsavel = ref.watch(membroAtualProvider)?.nome;

    final Widget corpo;
    if (os.hasError || empresa.hasError) {
      corpo = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Não foi possível preparar o PDF. Verifique sua conexão.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else if (detalhe == null ||
        dados == null ||
        (minhaAssinatura.isLoading && !minhaAssinatura.hasValue)) {
      corpo = const Center(child: CircularProgressIndicator());
    } else {
      final nomeArquivo = TipoDocumentoOs.daOs(detalhe)
          .nomeArquivo(detalhe.numero);
      corpo = _NomeDaAba(
        nome: nomeArquivo.replaceAll('.pdf', ''),
        child: PdfPreview(
          build: (formato) => gerarPdfOs(
            os: detalhe,
            empresa: dados,
            formato: formato,
            assinaturaEquipe: minhaAssinatura.value,
            nomeResponsavel: responsavel,
          ),
          pdfFileName: nomeArquivo,
          initialPageFormat: PdfPageFormat.a4,
          allowSharing: false,
          actions: [
            PdfPreviewAction(
              icon: const Icon(Icons.share_outlined),
              onPressed: (context, gerar, formato) async => compartilharPdf(
                await gerar(formato),
                nomeArquivo: nomeArquivo,
              ),
            ),
          ],
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          maxPageWidth: 700,
          loadingWidget: const CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          detalhe == null
              ? 'PDF da OS'
              : 'OS ${formatarNumeroOs(detalhe.numero)}',
        ),
      ),
      body: corpo,
    );
  }
}

/// No navegador, o nome que aparece ao salvar o PDF pela impressão vem do
/// título da aba. Enquanto esta tela está aberta, a aba se chama como o
/// arquivo ("Laudo-0002"); ao sair, volta a ser "GeraOS".
class _NomeDaAba extends StatefulWidget {
  const _NomeDaAba({required this.nome, required this.child});

  final String nome;
  final Widget child;

  @override
  State<_NomeDaAba> createState() => _NomeDaAbaState();
}

class _NomeDaAbaState extends State<_NomeDaAba> {
  var _cor = const Color(0xFF0B7A62);

  @override
  Widget build(BuildContext context) {
    _cor = Theme.of(context).colorScheme.primary.withValues(alpha: 1);
    return Title(title: widget.nome, color: _cor, child: widget.child);
  }

  @override
  void dispose() {
    SystemChrome.setApplicationSwitcherDescription(
      ApplicationSwitcherDescription(
        label: 'GeraOS',
        primaryColor: _cor.toARGB32(),
      ),
    );
    super.dispose();
  }
}
