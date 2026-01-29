// lib/screens/widgets/pdf_viewer_sf_widget.dart - VERSIONE CORRETTA
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'dart:io';

class PdfViewerSfWidget extends StatefulWidget {
  final String pdfPath;
  final String? title;
  final bool showControls;
  final bool showHeader;
  final int initialPage;
  final Color? backgroundColor;
  final ValueChanged<int>? onPageChanged;
  final ValueChanged<double>? onZoomChanged;
  final bool enableZoomControls;
  final bool enablePageNavigation;
  final bool enableTextSelection;

  const PdfViewerSfWidget({
    super.key,
    required this.pdfPath,
    this.title,
    this.showControls = true,
    this.showHeader = true,
    this.initialPage = 1,
    this.backgroundColor,
    this.onPageChanged,
    this.onZoomChanged,
    this.enableZoomControls = true,
    this.enablePageNavigation = true,
    this.enableTextSelection = true,
  });

  @override
  State<PdfViewerSfWidget> createState() => _PdfViewerSfWidgetState();
}

class _PdfViewerSfWidgetState extends State<PdfViewerSfWidget> {
  late PdfViewerController _pdfController;
  bool _isLoading = true;
  String? _errorMessage;
  int _totalPages = 0;
  int _currentPage = 1;
  double _zoomLevel = 1.0;
  final TextEditingController _pageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pdfController = PdfViewerController();
    _currentPage = widget.initialPage;
    _pageController.text = _currentPage.toString();
    _initializePdf();
  }

  void _initializePdf() {
    if (!File(widget.pdfPath).existsSync()) {
      setState(() {
        _errorMessage = 'File PDF non trovato: ${widget.pdfPath}';
        _isLoading = false;
      });
      return;
    }

    try {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) setState(() => _isLoading = false);
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Errore caricamento PDF: $e';
        _isLoading = false;
      });
    }
  }

  // ============ METODI DI NAVIGAZIONE ============
  void _gotoFirstPage() => _gotoPage(1);

  void _gotoPreviousPage() {
    if (_currentPage > 1) _gotoPage(_currentPage - 1);
  }

  void _gotoNextPage() {
    if (_currentPage < _totalPages) _gotoPage(_currentPage + 1);
  }

  void _gotoLastPage() => _gotoPage(_totalPages);

  void _gotoPage(int page) {
    if (page >= 1 && page <= _totalPages) {
      _pdfController.jumpToPage(page);
      _updateCurrentPage(page);
    }
  }

  void _updateCurrentPage(int page) {
    setState(() {
      _currentPage = page;
      _pageController.text = page.toString();
    });
    widget.onPageChanged?.call(page);
  }

  // ============ METODI DI ZOOM ============
  void _zoomIn() {
    final newZoom = (_zoomLevel * 1.2).clamp(0.5, 5.0);
    _pdfController.zoomLevel = newZoom;
    _updateZoom(newZoom);
  }

  void _zoomOut() {
    final newZoom = (_zoomLevel * 0.8).clamp(0.5, 5.0);
    _pdfController.zoomLevel = newZoom;
    _updateZoom(newZoom);
  }

  void _resetZoom() {
    _pdfController.zoomLevel = 1.0;
    _updateZoom(1.0);
  }

  void _updateZoom(double newZoom) {
    setState(() => _zoomLevel = newZoom);
    widget.onZoomChanged?.call(newZoom);
  }

  // ============ WIDGET CONTROLLI ============
  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      color: Colors.grey[800],
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            // NAVIGAZIONE PAGINE
            if (widget.enablePageNavigation) ...[
              IconButton(
                onPressed: _gotoFirstPage,
                icon: const Icon(Icons.first_page, color: Colors.white, size: 20),
                tooltip: 'Prima pagina',
                padding: const EdgeInsets.all(4),
              ),
              IconButton(
                onPressed: _gotoPreviousPage,
                icon: const Icon(Icons.chevron_left, color: Colors.white, size: 20),
                tooltip: 'Pagina precedente',
                padding: const EdgeInsets.all(4),
              ),

              // CAMPO INPUT PAGINA
              Container(
                width: 60,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                child: TextField(
                  controller: _pageController,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.all(4),
                    filled: true,
                    fillColor: Colors.grey[700],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: BorderSide.none,
                    ),
                    hintText: 'Pag.',
                    hintStyle: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  onSubmitted: (value) {
                    final page = int.tryParse(value);
                    if (page != null && page > 0) _gotoPage(page);
                  },
                ),
              ),

              // INDICATORE PAGINE
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  '/ $_totalPages',
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),

              IconButton(
                onPressed: _gotoNextPage,
                icon: const Icon(Icons.chevron_right, color: Colors.white, size: 20),
                tooltip: 'Pagina successiva',
                padding: const EdgeInsets.all(4),
              ),
              IconButton(
                onPressed: _gotoLastPage,
                icon: const Icon(Icons.last_page, color: Colors.white, size: 20),
                tooltip: 'Ultima pagina',
                padding: const EdgeInsets.all(4),
              ),

              const VerticalDivider(color: Colors.grey, width: 16, thickness: 1),
            ],

            // CONTROLLI ZOOM
            if (widget.enableZoomControls) ...[
              IconButton(
                onPressed: _zoomOut,
                icon: const Icon(Icons.zoom_out, color: Colors.white, size: 20),
                tooltip: 'Zoom Out (-20%)',
                padding: const EdgeInsets.all(4),
              ),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${(_zoomLevel * 100).toInt()}%',
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),

              IconButton(
                onPressed: _zoomIn,
                icon: const Icon(Icons.zoom_in, color: Colors.white, size: 20),
                tooltip: 'Zoom In (+20%)',
                padding: const EdgeInsets.all(4),
              ),

              IconButton(
                onPressed: _resetZoom,
                icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
                tooltip: 'Reset zoom (100%)',
                padding: const EdgeInsets.all(4),
              ),
            ],

            // RICARICA
            IconButton(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
                _initializePdf();
              },
              icon: const Icon(Icons.replay, color: Colors.white, size: 20),
              tooltip: 'Ricarica PDF',
              padding: const EdgeInsets.all(4),
            ),
          ],
        ),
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
          const SizedBox(width: 6),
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
                  'Pag. $_currentPage / $_totalPages',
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

    return SfPdfViewer.file(
      File(widget.pdfPath),
      controller: _pdfController,
      onDocumentLoaded: (PdfDocumentLoadedDetails details) {
        setState(() {
          _totalPages = details.document.pages.count;
          if (widget.initialPage > 1 && widget.initialPage <= _totalPages) {
            _gotoPage(widget.initialPage);
          }
        });
      },
      onPageChanged: (PdfPageChangedDetails details) {
        _updateCurrentPage(details.newPageNumber);
      },
      // NOTA: onZoomLevelChanged è stato rimosso perché non esiste nella versione corrente
      scrollDirection: PdfScrollDirection.vertical,
      canShowScrollHead: widget.showControls,
      canShowScrollStatus: widget.showControls,
      pageLayoutMode: PdfPageLayoutMode.single,
      interactionMode: PdfInteractionMode.pan,
      enableDoubleTapZooming: widget.enableZoomControls,
      enableTextSelection: widget.enableTextSelection,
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
    _pdfController.dispose();
    _pageController.dispose();
    super.dispose();
  }
}