import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

class PdfViewerSection extends StatelessWidget {
  final PdfController? pdfController;
  final String pdfName;
  final int currentPage;
  final int? totalPages;
  final Function() onPreviousPage;
  final Function() onNextPage;
  final bool showExpansionControls;
  final bool isExpanded;
  final Function(bool)? onExpansionToggle;

  const PdfViewerSection({
    required this.pdfController,
    required this.pdfName,
    required this.currentPage,
    required this.totalPages,
    required this.onPreviousPage,
    required this.onNextPage,
    this.showExpansionControls = true,
    this.isExpanded = false,
    this.onExpansionToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[900],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header con controlli
          _buildPdfHeader(context),
          // Viewer
          Expanded(
            child: _buildPdfViewer(),
          ),
        ],
      ),
    );
  }

  Widget _buildPdfHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: Colors.grey[800],
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                const Icon(Icons.picture_as_pdf, color: Colors.white, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    pdfName,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                onPressed: onPreviousPage,
                icon: const Icon(Icons.chevron_left, color: Colors.white, size: 18),
                tooltip: 'Pagina precedente',
                padding: const EdgeInsets.all(2),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  'Pag. $currentPage${totalPages != null ? '/$totalPages' : ''}',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
              IconButton(
                onPressed: onNextPage,
                icon: const Icon(Icons.chevron_right, color: Colors.white, size: 18),
                tooltip: 'Pagina successiva',
                padding: const EdgeInsets.all(2),
              ),
            ],
          ),
          if (showExpansionControls && onExpansionToggle != null)
            IconButton(
              onPressed: () => onExpansionToggle!(!isExpanded),
              icon: Icon(
                isExpanded ? Icons.fullscreen_exit : Icons.fullscreen,
                color: Colors.white,
                size: 18,
              ),
              tooltip: isExpanded ? 'Riduci PDF' : 'Espandi PDF',
              padding: const EdgeInsets.all(2),
            ),
        ],
      ),
    );
  }

  Widget _buildPdfViewer() {
    return pdfController != null
        ? PdfView(
      controller: pdfController!,
      scrollDirection: Axis.vertical,
      onPageChanged: (page) {},
      builders: PdfViewBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        documentLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
        pageLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
        errorBuilder: (_, error) => Center(child: Text('Errore PDF: $error')),
      ),
    )
        : const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 8),
          Text('Caricamento PDF...', style: TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}