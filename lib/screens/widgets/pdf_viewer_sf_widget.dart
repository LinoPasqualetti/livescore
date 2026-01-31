// lib/widgets/pdf_viewer_sf_widget.dart - VERSIONE CON PULSANTIERA IN FONDO

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class PdfViewerSfWidget extends StatefulWidget {
  final String pdfPath;
  final String? title;
  final int initialPage;
  final Color? backgroundColor;
  final VoidCallback? onClosePressed;

  const PdfViewerSfWidget({
    super.key,
    required this.pdfPath,
    this.title,
    this.initialPage = 1,
    this.backgroundColor,
    this.onClosePressed,
  });

  @override
  State<PdfViewerSfWidget> createState() => _PdfViewerSfWidgetState();
}

class _PdfViewerSfWidgetState extends State<PdfViewerSfWidget> {
  late PdfViewerController _pdfController;
  int _currentPage = 1;
  int _totalPages = 0;
  double _zoomLevel = 1.0;
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorDetails;
  final TextEditingController _pageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    print('📄 PDF Viewer init: ${widget.pdfPath}');

    _pdfController = PdfViewerController();
    _currentPage = widget.initialPage;
    _pageController.text = _currentPage.toString();

    // 🔥 TIMEOUT LUNGO PER PDF GRANDI
    Future.delayed(const Duration(seconds: 60), () {
      if (mounted && _isLoading) {
        print('⚠️ Timeout 60s per PDF grande');
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorDetails = 'Timeout caricamento (60 secondi)';
        });
      }
    });
  }

  @override
  void didUpdateWidget(PdfViewerSfWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    print('🔄 PDF VIEWER UPDATED: ${widget.pdfPath}');

    if (oldWidget.pdfPath != widget.pdfPath) {
      print('🔄 Cambio PDF: ${oldWidget.pdfPath} -> ${widget.pdfPath}');
      setState(() {
        _isLoading = true;
        _hasError = false;
        _errorDetails = null;
      });
    }

    if (oldWidget.initialPage != widget.initialPage) {
      print('🔄 Cambio pagina iniziale: ${oldWidget.initialPage} -> ${widget.initialPage}');
      _goToPage(widget.initialPage);
    }
  }

  void _goToPage(int page) {
    if (page > 0 && page <= _totalPages && _pdfController != null) {
      _pdfController.jumpToPage(page);
      setState(() {
        _currentPage = page;
        _pageController.text = page.toString();
      });
    }
  }

  void _zoomIn() {
    final newZoom = (_zoomLevel * 1.2).clamp(0.5, 5.0);
    _pdfController.zoomLevel = newZoom;
    setState(() => _zoomLevel = newZoom);
    print('🔍 Zoom in: ${(_zoomLevel * 100).toInt()}%');
  }

  void _zoomOut() {
    final newZoom = (_zoomLevel * 0.8).clamp(0.5, 5.0);
    _pdfController.zoomLevel = newZoom;
    setState(() => _zoomLevel = newZoom);
    print('🔍 Zoom out: ${(_zoomLevel * 100).toInt()}%');
  }

  void _resetZoom() {
    _pdfController.zoomLevel = 1.0;
    setState(() => _zoomLevel = 1.0);
    print('🔍 Reset zoom: 100%');
  }

  Widget _buildControlButton(IconData icon, VoidCallback onPressed, {Color? color, String? tooltip, double? iconSize}) {
    return Tooltip(
      message: tooltip ?? '',
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 1),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(3),
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: iconSize ?? 16,
                color: color ?? Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls() {
    final fileName = widget.title ?? widget.pdfPath.split('/').last;
    final shortName = fileName.length > 20 ? '${fileName.substring(0, 20)}...' : fileName;

    return Container(
      height: 32, // 👈 RIDOTTO AL MINIMO
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.85),
        border: Border(
          top: BorderSide(color: Colors.grey[700]!, width: 0.5),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // LATO SINISTRO: CHIUDI + INFO FILE
          Row(
            children: [
              // BOTTONE CHIUDI
              if (widget.onClosePressed != null)
                _buildControlButton(
                  Icons.close_rounded,
                  widget.onClosePressed!,
                  color: Colors.red[300],
                  tooltip: 'Chiudi PDF',
                  iconSize: 18,
                ),

              if (widget.onClosePressed != null)
                const SizedBox(width: 8),

              // INFO FILE
              Tooltip(
                message: fileName,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.grey[800],
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.picture_as_pdf,
                        color: _hasError ? Colors.red : Colors.green,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        shortName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // CENTRO: CONTROLLI PAGINA (solo se non c'è errore)
          if (!_hasError && _totalPages > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(3),
              ),
              child: Row(
                children: [
                  _buildControlButton(
                    Icons.first_page_rounded,
                        () => _goToPage(1),
                    tooltip: 'Prima pagina',
                  ),
                  const SizedBox(width: 1),

                  _buildControlButton(
                    Icons.chevron_left_rounded,
                        () => _goToPage(_currentPage - 1),
                    tooltip: 'Pagina precedente',
                  ),
                  const SizedBox(width: 4),

                  Container(
                    width: 30,
                    height: 22,
                    alignment: Alignment.center,
                    child: TextField(
                      controller: _pageController,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.zero,
                        isDense: true,
                        border: InputBorder.none,
                        filled: false,
                      ),
                      onSubmitted: (value) {
                        final page = int.tryParse(value);
                        if (page != null) _goToPage(page);
                      },
                    ),
                  ),

                  Text(
                    ' /$_totalPages',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(width: 4),

                  _buildControlButton(
                    Icons.chevron_right_rounded,
                        () => _goToPage(_currentPage + 1),
                    tooltip: 'Pagina successiva',
                  ),
                  const SizedBox(width: 1),

                  _buildControlButton(
                    Icons.last_page_rounded,
                        () => _goToPage(_totalPages),
                    tooltip: 'Ultima pagina',
                  ),
                ],
              ),
            ),

          // LATO DESTRO: ZOOM + STATO
          Row(
            children: [
              // CONTROLLI ZOOM (solo se non c'è errore)
              if (!_hasError && _totalPages > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.grey[800],
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Row(
                    children: [
                      _buildControlButton(
                        Icons.zoom_out_rounded,
                        _zoomOut,
                        tooltip: 'Zoom out (-)',
                      ),
                      const SizedBox(width: 4),

                      Container(
                        width: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.grey[700],
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          '${(_zoomLevel * 100).toInt()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(width: 4),

                      _buildControlButton(
                        Icons.zoom_in_rounded,
                        _zoomIn,
                        tooltip: 'Zoom in (+)',
                      ),
                      const SizedBox(width: 4),

                      _buildControlButton(
                        Icons.refresh_rounded,
                        _resetZoom,
                        tooltip: 'Reset zoom',
                      ),
                    ],
                  ),
                ),

              const SizedBox(width: 8),

              // INDICATORE STATO
              Tooltip(
                message: _hasError
                    ? 'ERRORE: $_errorDetails'
                    : _totalPages == 0
                    ? 'Caricamento in corso...'
                    : 'Pagina $_currentPage/$_totalPages\nZoom: ${(_zoomLevel * 100).toInt()}%',
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: _hasError
                        ? Colors.red[700]
                        : (_totalPages == 0 ? Colors.orange[700] : Colors.green[700]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _hasError
                        ? Icons.error_outline_rounded
                        : (_totalPages == 0 ? Icons.hourglass_bottom_rounded : Icons.check_rounded),
                    size: 12,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onDocumentLoaded(PdfDocumentLoadedDetails details) {
    print('✅ PDF LOADED SUCCESSFULLY');
    print('✅ Total pages: ${details.document.pages.count}');

    if (mounted) {
      setState(() {
        _totalPages = details.document.pages.count;
        _isLoading = false;
        _hasError = false;
        _errorDetails = null;
      });

      if (widget.initialPage > 1 && widget.initialPage <= _totalPages) {
        print('📄 Going to initial page: ${widget.initialPage}');
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            _goToPage(widget.initialPage);
          }
        });
      }
    }
  }

  void _onDocumentLoadFailed(PdfDocumentLoadFailedDetails details) {
    print('❌ PDF LOAD FAILED: ${details.error}');
    print('❌ Error message: ${details.description}');

    if (mounted) {
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorDetails = '${details.error}\n${details.description}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.backgroundColor ?? Colors.grey[900],
      body: SafeArea(
        child: Column(
          children: [
            // SPAZIO VUOTO PER EVENTUALI PULSANTI SUPERIORI (opzionale)
            if (widget.onClosePressed != null)
              Container(
                height: 40,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70, size: 24),
                  onPressed: widget.onClosePressed,
                  tooltip: 'Chiudi',
                ),
              ),

            // PDF VIEWER (occupa tutto lo spazio disponibile)
            Expanded(
              child: _hasError
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 50),
                    const SizedBox(height: 16),
                    const Text(
                      'Errore caricamento PDF',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    if (_errorDetails != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          _errorDetails!,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _isLoading = true;
                          _hasError = false;
                          _errorDetails = null;
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Riprova'),
                    ),
                  ],
                ),
              )
                  : SfPdfViewer.file(
                File(widget.pdfPath),
                controller: _pdfController,
                onDocumentLoaded: _onDocumentLoaded,
                onDocumentLoadFailed: _onDocumentLoadFailed,
                onPageChanged: (PdfPageChangedDetails details) {
                  if (mounted) {
                    setState(() {
                      _currentPage = details.newPageNumber;
                      _pageController.text = _currentPage.toString();
                    });
                  }
                },
                scrollDirection: PdfScrollDirection.vertical,
                pageLayoutMode: PdfPageLayoutMode.single,
                enableDoubleTapZooming: true,
                enableTextSelection: false,
                interactionMode: PdfInteractionMode.pan,
                initialZoomLevel: _zoomLevel,
                canShowScrollHead: false,
                canShowScrollStatus: false,
                enableDocumentLinkAnnotation: false,
                canShowPaginationDialog: false,
              ),
            ),

            // PULSANTIERA IN FONDO (altezza ridotta)
            _buildBottomControls(),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    print('🔴 PDF VIEWER DISPOSED');
    _pdfController.dispose();
    _pageController.dispose();
    super.dispose();
  }
}