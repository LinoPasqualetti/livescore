// lib/screens/widgets/pdf_viewer_sf_widget.dart - VERSIONE RAZIONALIZZATA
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
  final VoidCallback? onClosePressed; // NUOVO: callback per chiudere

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
    this.onClosePressed, // NUOVO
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

  // ============ WIDGET CONTROLLI RAZIONALIZZATI ============
  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      color: Colors.grey[800],
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 1. NOME FILE E INFO
            if (widget.showHeader) ...[
              const Icon(Icons.picture_as_pdf, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Container(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  widget.title ?? widget.pdfPath.split('/').last,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '$_currentPage/$_totalPages',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const VerticalDivider(color: Colors.grey, width: 16, thickness: 0.5),
            ],

            // 2. NAVIGAZIONE PAGINE COMPATTA
            if (widget.enablePageNavigation) ...[
              // PRIMA PAGINA
              _buildControlButton(
                icon: Icons.first_page,
                tooltip: 'Prima pagina',
                onPressed: _gotoFirstPage,
                isDisabled: _currentPage <= 1,
              ),

              // PAGINA PRECEDENTE
              _buildControlButton(
                icon: Icons.chevron_left,
                tooltip: 'Pagina precedente',
                onPressed: _gotoPreviousPage,
                isDisabled: _currentPage <= 1,
              ),

              // CAMPO INPUT PAGINA (solo numero)
              Container(
                width: 45,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                child: TextField(
                  controller: _pageController,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                    filled: true,
                    fillColor: Colors.grey[700],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(3),
                      borderSide: BorderSide.none,
                    ),
                    hintText: '#',
                    hintStyle: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                  onSubmitted: (value) {
                    final page = int.tryParse(value);
                    if (page != null && page > 0) _gotoPage(page);
                  },
                ),
              ),

              // PAGINA SUCCESSIVA
              _buildControlButton(
                icon: Icons.chevron_right,
                tooltip: 'Pagina successiva',
                onPressed: _gotoNextPage,
                isDisabled: _currentPage >= _totalPages,
              ),

              // ULTIMA PAGINA
              _buildControlButton(
                icon: Icons.last_page,
                tooltip: 'Ultima pagina',
                onPressed: _gotoLastPage,
                isDisabled: _currentPage >= _totalPages,
              ),

              const VerticalDivider(color: Colors.grey, width: 12, thickness: 0.5),
            ],

            // 3. CONTROLLI ZOOM COMPATTI
            if (widget.enableZoomControls) ...[
              // ZOOM OUT
              _buildControlButton(
                icon: Icons.zoom_out,
                tooltip: 'Zoom Out',
                onPressed: _zoomOut,
                isDisabled: _zoomLevel <= 0.5,
              ),

              // INDICATORE ZOOM
              Container(
                constraints: const BoxConstraints(minWidth: 40),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '${(_zoomLevel * 100).toInt()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              // ZOOM IN
              _buildControlButton(
                icon: Icons.zoom_in,
                tooltip: 'Zoom In',
                onPressed: _zoomIn,
                isDisabled: _zoomLevel >= 5.0,
              ),

              // RESET ZOOM
              _buildControlButton(
                icon: Icons.refresh,
                tooltip: 'Reset zoom',
                onPressed: _resetZoom,
              ),

              const VerticalDivider(color: Colors.grey, width: 12, thickness: 0.5),
            ],

            // 4. PULSANTI UTILITY
            // RICARICA
            _buildControlButton(
              icon: Icons.replay,
              tooltip: 'Ricarica PDF',
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
                _initializePdf();
              },
            ),

            // CHIUDI (NUOVO)
            if (widget.onClosePressed != null) ...[
              const VerticalDivider(color: Colors.grey, width: 12, thickness: 0.5),
              _buildControlButton(
                icon: Icons.close,
                tooltip: 'Chiudi PDF',
                onPressed: widget.onClosePressed,
                color: Colors.red[300],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Helper per creare bottoni uniformi
  Widget _buildControlButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool isDisabled = false,
    Color? color,
  }) {
    return IconButton(
      onPressed: isDisabled ? null : onPressed,
      icon: Icon(
        icon,
        color: isDisabled ? Colors.grey[500] : (color ?? Colors.white),
        size: 18,
      ),
      tooltip: tooltip,
      padding: const EdgeInsets.all(2),
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      splashRadius: 16,
    );
  }

  Widget _buildPdfContent() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Caricamento PDF...', style: TextStyle(color: Colors.white, fontSize: 12)),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error, color: Colors.red, size: 48),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
                _initializePdf();
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Riprova', style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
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