/// ============================================================================
/// LIB/SCREENS/PRODUCI_SOMMARIO_PDF/WIDGETS/PDF_VIEWER_WIDGET.DART
/// ============================================================================
///
/// WIDGET PER VISUALIZZAZIONE PDF CON CONTROLLI AVANZATI
///
/// DESCRIZIONE:
///   Widget cross-platform per visualizzare documenti PDF con:
///   - Navigazione pagine (avanti/indietro, salto a pagina specifica)
///   - Controllo zoom (zoom in/out, reset)
///   - Intestazione informativa
///   - Supporto multi-piattaforma (Android, iOS, Windows, Web)
///   - Metodi pubblici per controllo esterno
///
/// DIPENDENZE:
///   - pdfx: ^2.0.0 (per visualizzazione PDF)
///
/// UTILIZZO:
///   ```dart
///   PdfViewerWidget(
///     pdfPath: '/percorso/file.pdf',
///     title: 'Documento PDF',
///     showControls: true,
///     initialPage: 5,
///     backgroundColor: Colors.grey[900],
///   )
///   ```
///
/// AUTORE: [Il tuo nome/team]
/// DATA CREAZIONE: ${DateTime.now().toString()}
/// VERSIONE: 1.1.0 (Aggiunti metodi pubblici per controllo esterno)
/// ============================================================================

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import 'dart:io';

class PdfViewerWidget extends StatefulWidget {
  final String pdfPath;
  final String? title;
  final bool showControls;
  final double initialZoom;
  final int initialPage;
  final Color? backgroundColor;
  final bool showHeader;
  final void Function(int page)? onPageChanged;
  final void Function(double zoom)? onZoomChanged;

  const PdfViewerWidget({
    super.key,
    required this.pdfPath,
    this.title,
    this.showControls = true,
    this.initialZoom = 1.0,
    this.initialPage = 1,
    this.backgroundColor,
    this.showHeader = true,
    this.onPageChanged,
    this.onZoomChanged,
  });

  @override
  State<PdfViewerWidget> createState() => _PdfViewerWidgetState();
}

class _PdfViewerWidgetState extends State<PdfViewerWidget> {
  // VARIABILI DI STATO
  PdfController? _pdfController;
  int _currentPage = 1;
  int? _totalPages;
  double _zoomLevel = 1.0;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _zoomLevel = widget.initialZoom;
    _initializePdf();
  }

  Future<void> _initializePdf() async {
    try {
      if (!File(widget.pdfPath).existsSync()) {
        throw Exception('File PDF non trovato: ${widget.pdfPath}');
      }

      _pdfController = PdfController(
        document: PdfDocument.openFile(widget.pdfPath),
      );

      final pageCount = await _pdfController!.pagesCount;

      setState(() {
        _totalPages = pageCount;
        _isLoading = false;
      });

      if (widget.initialPage > 1) {
        await Future.delayed(const Duration(milliseconds: 100));
        await _gotoPage(widget.initialPage);
      }

    } catch (e) {
      setState(() {
        _errorMessage = 'Errore caricamento PDF: $e';
        _isLoading = false;
      });
      debugPrint('❌ PDF Viewer - Errore: $e');
    }
  }

  // ==============================================
  // METODI PRIVATI PER NAVIGAZIONE INTERNA
  // ==============================================

  Future<void> _gotoPage(int page) async {
    if (_pdfController != null && page >= 1 && (_totalPages == null || page <= _totalPages!)) {
      _pdfController!.jumpToPage(page - 1); // Rimuovi await - il metodo è sincrono
      setState(() {
        _currentPage = page;
      });
      widget.onPageChanged?.call(page);
    }
  }



  Future<void> _gotoPreviousPage() async {
    if (_currentPage > 1) {
      await _gotoPage(_currentPage - 1);
    }
  }

  Future<void> _gotoNextPage() async {
    if (_totalPages != null && _currentPage < _totalPages!) {
      await _gotoPage(_currentPage + 1);
    }
  }

  void _updateZoom(double newZoom) {
    setState(() {
      _zoomLevel = newZoom.clamp(0.5, 3.0);
    });
    widget.onZoomChanged?.call(_zoomLevel);
  }

  // ==============================================
  // METODI PUBBLICI PER CONTROLLO ESTERNO
  // ==============================================

  /// 🔥 METODO PUBBLICO - Naviga a una pagina specifica
  Future<void> jumpToPage(int page) async {
    _gotoPage(page); // Non serve await poiché _gotoPage ora è sincrono per jumpToPage
  }

  /// 🔥 METODO PUBBLICO - Ottiene la pagina corrente
  int getCurrentPage() {
    return _currentPage;
  }

  /// 🔥 METODO PUBBLICO - Ottiene il numero totale di pagine
  int? getTotalPages() {
    return _totalPages;
  }

  /// 🔥 METODO PUBBLICO - Ricarica il PDF
  Future<void> reloadPdf() async {
    setState(() => _isLoading = true);
    await _initializePdf();
  }

  /// 🔥 METODO PUBBLICO - Ottiene il livello di zoom corrente
  double getZoomLevel() {
    return _zoomLevel;
  }

  /// 🔥 METODO PUBBLICO - Imposta il livello di zoom
  void setZoomLevel(double zoom) {
    _updateZoom(zoom);
  }

  /// 🔥 METODO PUBBLICO - Resetta il zoom al 100%
  void resetZoom() {
    _updateZoom(1.0);
  }

  // ==============================================
  // UI E WIDGETS
  // ==============================================

  Future<void> _showZoomDialog(BuildContext context) async {
    final zoomController = TextEditingController(
      text: (_zoomLevel * 100).toInt().toString(),
    );

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Imposta livello zoom'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: zoomController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Zoom (%)',
                hintText: 'Es. 100, 150, 75',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                TextButton(
                  onPressed: () {
                    final value = double.tryParse(zoomController.text);
                    if (value != null && value >= 10 && value <= 300) {
                      _updateZoom(value / 100);
                      Navigator.pop(context);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Inserire un valore tra 10 e 300'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  child: const Text('APPLICA'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('ANNULLA'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: widget.backgroundColor ?? Colors.grey[900],
      child: Column(
        children: [
          if (widget.showHeader && widget.showControls) _buildHeader(),
          Expanded(
            child: _isLoading
                ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Caricamento PDF...',
                      style: TextStyle(color: Colors.white)),
                ],
              ),
            )
                : _errorMessage != null
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error, color: Colors.red, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _initializePdf(),
                    child: const Text('Riprova'),
                  ),
                ],
              ),
            )
                : _buildPdfViewer(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final fileName = widget.title ?? widget.pdfPath.split('/').last;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Colors.grey[800],
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                const Icon(Icons.picture_as_pdf, color: Colors.white, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      if (_totalPages != null)
                        Text(
                          'Pagine: $_totalPages • Dimensione: ${_getFileSize()}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (widget.showControls) ...[
            _buildNavigationControls(),
            const SizedBox(width: 16),
            _buildZoomControls(),
          ],
        ],
      ),
    );
  }

  Widget _buildNavigationControls() {
    return Row(
      children: [
        IconButton(
          onPressed: () => _gotoPage(1),
          icon: const Icon(Icons.first_page, color: Colors.white),
          tooltip: 'Prima pagina',
          iconSize: 20,
        ),
        IconButton(
          onPressed: _gotoPreviousPage,
          icon: const Icon(Icons.chevron_left, color: Colors.white),
          tooltip: 'Pagina precedente',
          iconSize: 20,
        ),
        Container(
          width: 60,
          height: 32,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
          ),
          child: TextField(
            controller: TextEditingController(text: _currentPage.toString()),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Colors.black),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: 'Pag.',
            ),
            onSubmitted: (value) {
              final page = int.tryParse(value);
              if (page != null) _gotoPage(page);
            },
          ),
        ),
        Text(
          '${_totalPages != null ? '/$_totalPages' : ''}',
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
        IconButton(
          onPressed: _gotoNextPage,
          icon: const Icon(Icons.chevron_right, color: Colors.white),
          tooltip: 'Pagina successiva',
          iconSize: 20,
        ),
        IconButton(
          onPressed: () {
            if (_totalPages != null) _gotoPage(_totalPages!);
          },
          icon: const Icon(Icons.last_page, color: Colors.white),
          tooltip: 'Ultima pagina',
          iconSize: 20,
        ),
      ],
    );
  }

  Widget _buildZoomControls() {
    return Row(
      children: [
        IconButton(
          onPressed: () => _updateZoom(_zoomLevel * 0.8),
          icon: const Icon(Icons.zoom_out, color: Colors.white),
          tooltip: 'Zoom Out',
        ),
        GestureDetector(
          onTap: () => _showZoomDialog(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.grey[700],
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '${(_zoomLevel * 100).toInt()}%',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
        IconButton(
          onPressed: () => _updateZoom(_zoomLevel * 1.2),
          icon: const Icon(Icons.zoom_in, color: Colors.white),
          tooltip: 'Zoom In',
        ),
        IconButton(
          onPressed: () => _updateZoom(1.0),
          icon: const Icon(Icons.refresh, color: Colors.white),
          tooltip: 'Reset zoom',
        ),
      ],
    );
  }

  Widget _buildPdfViewer() {
    if (_pdfController == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return PdfView(
      controller: _pdfController!,
      scrollDirection: Axis.vertical,
      onPageChanged: (page) {
        setState(() {
          _currentPage = page + 1;
        });
        widget.onPageChanged?.call(page + 1);
      },
      builders: PdfViewBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        documentLoaderBuilder: (_) => const Center(
          child: CircularProgressIndicator(),
        ),
        pageLoaderBuilder: (_) => const Center(
          child: CircularProgressIndicator(),
        ),
        errorBuilder: (_, error) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, color: Colors.red, size: 48),
              const SizedBox(height: 16),
              Text(
                'Errore visualizzazione PDF: $error',
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getFileSize() {
    try {
      final file = File(widget.pdfPath);
      if (file.existsSync()) {
        final sizeInBytes = file.lengthSync();
        if (sizeInBytes < 1024) {
          return '${sizeInBytes} B';
        } else if (sizeInBytes < 1024 * 1024) {
          return '${(sizeInBytes / 1024).toStringAsFixed(1)} KB';
        } else {
          return '${(sizeInBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
        }
      }
    } catch (_) {}
    return 'N/D';
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }
}

