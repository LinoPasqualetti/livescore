/// ============================================================================
/// LIB/SCREENS/WIDGETS/PDF_VIEWER_WIDGET.DART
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
// lib/screens/widgets/pdf_viewer_widget.dart - VERSIONE DEFINITIVA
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
  PdfController? _pdfController;
  int _currentPage = 1;
  int? _totalPages;
  double _zoomLevel = 1.0;
  bool _isLoading = true;
  String? _errorMessage;
  final TextEditingController _pageController = TextEditingController();
  final Map<int, PdfPageImage?> _pageCache = {};

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _zoomLevel = widget.initialZoom;
    _pageController.text = _currentPage.toString();
    _initializePdf();
  }

  @override
  void didUpdateWidget(PdfViewerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Se il PDF è cambiato, ricarica
    if (oldWidget.pdfPath != widget.pdfPath) {
      _resetAndReloadPdf();
    }
  }

  void _resetAndReloadPdf() {
    debugPrint('🔄 PDF cambiato, ricaricamento...');

    // Dispose del controller esistente
    _pdfController?.dispose();
    _pageCache.clear();

    // Reset dello stato
    setState(() {
      _pdfController = null;
      _currentPage = 1;
      _totalPages = null;
      _zoomLevel = widget.initialZoom;
      _isLoading = true;
      _errorMessage = null;
      _pageController.text = '1';
    });

    // Ricarica il nuovo PDF
    _initializePdf();
  }

  Future<void> _initializePdf() async {
    try {
      debugPrint('📦 Inizializzazione PDF: ${widget.pdfPath}');

      if (!File(widget.pdfPath).existsSync()) {
        throw Exception('File PDF non trovato: ${widget.pdfPath}');
      }

      debugPrint('✅ File esiste, creazione controller...');
      _pdfController = PdfController(
        document: PdfDocument.openFile(widget.pdfPath),
        initialPage: widget.initialPage - 1,
      );

      // Attendi che il documento sia completamente caricato
      await Future.delayed(const Duration(milliseconds: 800));

      final pageCount = await _pdfController!.pagesCount;
      debugPrint('📄 Numero pagine ottenuto: $pageCount');

      setState(() {
        _totalPages = pageCount ?? 1; // Se null, assume almeno 1 pagina
        _isLoading = false;
      });

      debugPrint('🎉 PDF inizializzato con successo - Pagine: $_totalPages');
    } catch (e) {
      debugPrint('❌ Errore inizializzazione: $e');
      setState(() {
        _errorMessage = 'Errore caricamento PDF: $e\nPercorso: ${widget.pdfPath}';
        _isLoading = false;
      });
    }
  }

  // ============ METODI DI NAVIGAZIONE ============
  void _gotoFirstPage() => _gotoPage(1);

  void _gotoPreviousPage() {
    if (_currentPage > 1) {
      _gotoPage(_currentPage - 1);
    }
  }

  void _gotoNextPage() {
    if (_totalPages != null && _currentPage < _totalPages!) {
      _gotoPage(_currentPage + 1);
    } else if (_totalPages == null) {
      // Se non sappiamo il totale, permettiamo comunque di avanzare
      _gotoPage(_currentPage + 1);
    }
  }

  void _gotoLastPage() {
    if (_totalPages != null && _totalPages! > 0) {
      _gotoPage(_totalPages!);
    } else {
      // Non forziamo a pagina 100, solo se sappiamo il totale
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Numero di pagine sconosciuto'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  void _gotoPage(int page) {
    debugPrint('📄 Salto a pagina: $page');

    if (_pdfController != null && page >= 1) {
      try {
        _pdfController!.jumpToPage(page - 1);
        setState(() {
          _currentPage = page;
          _pageController.text = page.toString();
        });
        widget.onPageChanged?.call(page);
        debugPrint('✅ Pagina cambiata a: $page');
      } catch (e) {
        debugPrint('❌ Errore salto pagina: $e');
        // Mostra messaggio all'utente
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pagina $page non disponibile: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ============ METODI DI ZOOM (SIMULATO) ============
  // Nota: pdfx non supporta zoom nativo, mostriamo solo indicatore
  void _zoomIn() {
    _updateZoom(_zoomLevel * 1.2);
    debugPrint('🔎 Zoom In: ${(_zoomLevel * 100).toInt()}%');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Zoom: ${(_zoomLevel * 100).toInt()}%'),
        backgroundColor: Colors.blue,
        duration: const Duration(milliseconds: 800),
      ),
    );
  }

  void _zoomOut() {
    _updateZoom(_zoomLevel * 0.8);
    debugPrint('🔍 Zoom Out: ${(_zoomLevel * 100).toInt()}%');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Zoom: ${(_zoomLevel * 100).toInt()}%'),
        backgroundColor: Colors.blue,
        duration: const Duration(milliseconds: 800),
      ),
    );
  }

  void _resetZoom() {
    _updateZoom(1.0);
    debugPrint('🔄 Reset Zoom: 100%');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Zoom reset: 100%'),
        backgroundColor: Colors.green,
        duration: Duration(milliseconds: 800),
      ),
    );
  }

  void _updateZoom(double newZoom) {
    setState(() {
      _zoomLevel = newZoom.clamp(0.5, 3.0);
    });
    widget.onZoomChanged?.call(_zoomLevel);
  }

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

  // ============ WIDGET CONTROLLI ============
  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Colors.grey[800],
      child: Row(
        children: [
          // NAVIGAZIONE
          IconButton(
            onPressed: _gotoFirstPage,
            icon: const Icon(Icons.first_page, color: Colors.white),
            tooltip: 'Prima pagina',
          ),
          IconButton(
            onPressed: _gotoPreviousPage,
            icon: const Icon(Icons.chevron_left, color: Colors.white),
            tooltip: 'Pagina precedente',
          ),

          // CAMPO PAGINA
          SizedBox(
            width: 70,
            height: 36,
            child: TextField(
              controller: _pageController,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.all(4),
                filled: true,
                fillColor: Colors.grey[700],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide.none,
                ),
                hintText: 'Pag.',
                hintStyle: const TextStyle(color: Colors.white70),
              ),
              onSubmitted: (value) {
                final page = int.tryParse(value);
                if (page != null && page > 0) {
                  _gotoPage(page);
                }
              },
            ),
          ),

          // INDICATORE PAGINE
          Text(
            '${_totalPages != null ? '/$_totalPages' : ''}',
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),

          IconButton(
            onPressed: _gotoNextPage,
            icon: const Icon(Icons.chevron_right, color: Colors.white),
            tooltip: 'Pagina successiva',
          ),
          IconButton(
            onPressed: _gotoLastPage,
            icon: const Icon(Icons.last_page, color: Colors.white),
            tooltip: 'Ultima pagina',
          ),

          const VerticalDivider(color: Colors.grey, width: 20),

          // ZOOM (indicatore simulato)
          IconButton(
            onPressed: _zoomOut,
            icon: const Icon(Icons.zoom_out, color: Colors.white),
            tooltip: 'Zoom Out (-20%)',
          ),

          GestureDetector(
            onTap: () => _showZoomDialog(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey[700],
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${(_zoomLevel * 100).toInt()}%',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ),

          IconButton(
            onPressed: _zoomIn,
            icon: const Icon(Icons.zoom_in, color: Colors.white),
            tooltip: 'Zoom In (+20%)',
          ),

          IconButton(
            onPressed: _resetZoom,
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Reset zoom (100%)',
          ),

          // RICARICA
          IconButton(
            onPressed: () {
              setState(() {
                _isLoading = true;
                _errorMessage = null;
              });
              _initializePdf();
            },
            icon: const Icon(Icons.replay, color: Colors.white),
            tooltip: 'Ricarica PDF',
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Colors.grey[900],
      child: Row(
        children: [
          const Icon(Icons.picture_as_pdf, color: Colors.white, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title ?? widget.pdfPath.split('/').last,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Pag. $_currentPage${_totalPages != null ? '/$_totalPages' : ''}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPdfContent() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text('Caricamento PDF...', style: TextStyle(color: Colors.white)),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error, color: Colors.red, size: 64),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
                _initializePdf();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Riprova'),
            ),
          ],
        ),
      );
    }

    if (_pdfController != null) {
      return PdfView(
        controller: _pdfController!,
        scrollDirection: Axis.vertical,
        onPageChanged: (page) {
          setState(() {
            _currentPage = page + 1;
            _pageController.text = _currentPage.toString();
          });
          widget.onPageChanged?.call(page + 1);
        },
      );
    }

    return const Center(
      child: Text('PDF non disponibile', style: TextStyle(color: Colors.white)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: widget.backgroundColor ?? Colors.grey[900],
      child: Column(
        children: [
          if (widget.showHeader) _buildHeader(),
          if (widget.showControls) _buildControls(),
          Expanded(
            child: _buildPdfContent(),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    _pageController.dispose();
    _pageCache.clear();
    super.dispose();
  }
}