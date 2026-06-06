// lib/screens/widgets/pdf_viewer_sf_widget.dart
// VERSIONE CON CARICAMENTO ASINCRONO

import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:csv/csv.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:async';

class PdfBookmarkItem {
  final String title;
  final int pageNumber;
  final int level;
  final List<PdfBookmarkItem> children;

  PdfBookmarkItem({
    required this.title,
    required this.pageNumber,
    this.level = 0,
    this.children = const [],
  });
}

class PdfViewerSfWidget extends StatefulWidget {
  final String pdfPath;
  final String? title;
  final int initialPage;
  final Color? backgroundColor;
  final VoidCallback? onClosePressed;
  final Function(List<PdfBookmarkItem> bookmarks)? onBookmarksExtracted;

  const PdfViewerSfWidget({
    super.key,
    required this.pdfPath,
    this.title,
    this.initialPage = 1,
    this.backgroundColor,
    this.onClosePressed,
    this.onBookmarksExtracted,
  });

  @override
  State<PdfViewerSfWidget> createState() => _PdfViewerSfWidgetState();
}

class _PdfViewerSfWidgetState extends State<PdfViewerSfWidget> {
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();
  PdfViewerController? _pdfController;
  int _currentPage = 1;
  int _totalPages = 0;
  bool _hasError = false;
  double _zoomLevel = 1.0;
  String? _errorMessage;
  bool _isDisposed = false;
  bool _isValidating = true;
  bool _isValidPdf = false;
  final TextEditingController _pageController = TextEditingController();
  bool _isDocumentLoaded = false;

  // 🔥 Flag per evitare doppi caricamenti
  bool _isLoading = false;

  // Timer per il caricamento ritardato
  Timer? _loadTimer;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _pageController.text = _currentPage.toString();
    _validatePdf();
  }

  String _getFileName() {
    return widget.pdfPath.split('/').last.split('\\').last;
  }

  Future<void> _validatePdf() async {
    try {
      final file = File(widget.pdfPath);
      if (!await file.exists()) throw Exception('File non trovato');

      final bytes = await file.openRead(0, 5).first;
      if (!String.fromCharCodes(bytes).startsWith('%PDF')) throw Exception('Non è un PDF valido');

      if (mounted && !_isDisposed) {
        setState(() {
          _isValidPdf = true;
          _isValidating = false;
        });

        // 🔥 NON creare subito il controller! Aspetta che la UI sia pronta
        // _pdfController = PdfViewerController(); <-- RIMOSSO

      }
    } catch (e) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isValidPdf = false;
          _isValidating = false;
          _hasError = true;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  void _goToPage(int page) {
    if (_pdfController != null && page >= 1 && page <= _totalPages) {
      _pdfController!.jumpToPage(page);
      setState(() {
        _currentPage = page;
        _pageController.text = page.toString();
      });
    }
  }

  void _zoomIn() {
    if (_pdfController != null) {
      _zoomLevel = (_zoomLevel * 1.2).clamp(0.5, 3.0);
      _pdfController!.zoomLevel = _zoomLevel;
    }
  }

  void _zoomOut() {
    if (_pdfController != null) {
      _zoomLevel = (_zoomLevel * 0.8).clamp(0.5, 3.0);
      _pdfController!.zoomLevel = _zoomLevel;
    }
  }

  void _resetZoom() {
    if (_pdfController != null) {
      _zoomLevel = 1.0;
      _pdfController!.zoomLevel = 1.0;
    }
  }

  void _showBookmarks() {
    if (_pdfViewerKey.currentState != null) {
      _pdfViewerKey.currentState?.openBookmarkView();
    }
  }

  // 🔥 CARICAMENTO RITARDATO DEL PDF
  void _startDelayedLoading() {
    if (_loadTimer != null) return;
    if (_isLoading) return;

    _loadTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted && !_isDisposed && _isValidPdf) {
        _loadPdfWithDelay();
      }
    });
  }

  Future<void> _loadPdfWithDelay() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    // Usa compute per spostare il lavoro fuori dal main thread
    // (se possibile, altrimenti usa Future.microtask)

    await Future.delayed(Duration.zero);

    if (mounted) {
      setState(() {
        _pdfController = PdfViewerController();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.backgroundColor ?? Colors.grey[900],
      body: Column(
        children: [
          if (widget.onClosePressed != null)
            Container(
              height: 30,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                onPressed: widget.onClosePressed,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ),
          Expanded(child: _buildContent()),
          if (!_hasError && _isValidPdf && _totalPages > 0)
            SafeArea(top: false, child: _buildBottomBar()),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isValidating) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_isValidPdf || _hasError) {
      return _buildErrorWidget();
    }

    // 🔥 Mostra un indicatore di caricamento prima che Syncfusion parta
    if (_pdfController == null) {
      // Avvia il caricamento ritardato
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startDelayedLoading();
      });

      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Preparazione PDF...'),
          ],
        ),
      );
    }

    return _buildPdfViewer();
  }

  Widget _buildPdfViewer() {
    return SfPdfViewer.file(
      File(widget.pdfPath),
      key: _pdfViewerKey,
      controller: _pdfController!,
      onDocumentLoaded: (details) {
        if (_isDisposed || !mounted) return;

        print('✅ Documento caricato: ${details.document.pages.count} pagine');

        setState(() {
          _totalPages = details.document.pages.count;
          _isDocumentLoaded = true;
        });

        // Vai alla pagina richiesta DOPO che il documento è caricato
        if (widget.initialPage > 1) {
          // Usa un ritardo più lungo per permettere al render di stabilizzarsi
          Future.delayed(const Duration(milliseconds: 200), () {
            if (mounted && !_isDisposed) {
              _goToPage(widget.initialPage);
            }
          });
        }
      },
      onDocumentLoadFailed: (details) {
        if (_isDisposed || !mounted) return;
        setState(() {
          _hasError = true;
          _errorMessage = details.error;
          _isDocumentLoaded = false;
        });
      },
      onPageChanged: (details) {
        if (mounted) {
          setState(() {
            _currentPage = details.newPageNumber;
            _pageController.text = details.newPageNumber.toString();
          });
        }
      },
      onZoomLevelChanged: (details) {
        if (mounted) setState(() => _zoomLevel = details.newZoomLevel);
      },
      pageLayoutMode: PdfPageLayoutMode.single,
      enableTextSelection: false,
      canShowScrollHead: false,
      canShowScrollStatus: false,
    );
  }

  Widget _buildBottomBar() {
    final isPortrait = MediaQuery.of(context).orientation == Orientation.portrait;

    return Container(
      height: isPortrait ? 75 : 48,
      color: Colors.black87,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: isPortrait
          ? Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 20,
            child: Center(
              child: Text(
                widget.title ?? _getFileName(),
                style: const TextStyle(color: Colors.white54, fontSize: 10),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: const Icon(Icons.bookmark, color: Colors.white70, size: 18),
                onPressed: _isDocumentLoaded ? _showBookmarks : null,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                tooltip: 'Segnalibri',
              ),
              _buildNavigationControls(compact: true),
              const VerticalDivider(color: Colors.white24, indent: 8, endIndent: 8),
              _buildZoomControls(compact: true),
            ],
          ),
        ],
      )
          : Row(
        children: [
          Expanded(child: _buildTitleSection()),
          IconButton(
            icon: const Icon(Icons.bookmark, color: Colors.white70, size: 22),
            onPressed: _isDocumentLoaded ? _showBookmarks : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'Segnalibri',
          ),
          const SizedBox(width: 8),
          _buildNavigationControls(),
          const SizedBox(width: 16),
          _buildZoomControls(),
        ],
      ),
    );
  }

  Widget _buildTitleSection() {
    return Row(
      children: [
        const Icon(Icons.picture_as_pdf, color: Colors.green, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            widget.title ?? _getFileName(),
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.save_alt, color: Colors.white70, size: 18),
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Esportazione CSV non disponibile per questo PDF'),
                backgroundColor: Colors.orange,
              ),
            );
          },
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          tooltip: 'Esporta (non disponibile)',
        ),
      ],
    );
  }

  Widget _buildNavigationControls({bool compact = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact)
          IconButton(
            icon: const Icon(Icons.first_page, color: Colors.white, size: 22),
            onPressed: _currentPage > 1 ? () => _goToPage(1) : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'Prima pagina',
          ),
        IconButton(
          icon: Icon(Icons.chevron_left, color: Colors.white, size: compact ? 22 : 26),
          onPressed: _currentPage > 1 ? () => _goToPage(_currentPage - 1) : null,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 30 : 36, minHeight: 36),
          tooltip: 'Pagina precedente',
        ),
        Container(
          width: compact ? 38 : 45,
          height: 26,
          decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(4)),
          child: TextField(
            controller: _pageController,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: compact ? 11 : 13, fontWeight: FontWeight.bold),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
            onSubmitted: (value) => _goToPage(int.tryParse(value) ?? _currentPage),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('/ $_totalPages', style: TextStyle(color: Colors.white70, fontSize: compact ? 10 : 12)),
        ),
        IconButton(
          icon: Icon(Icons.chevron_right, color: Colors.white, size: compact ? 22 : 26),
          onPressed: _currentPage < _totalPages ? () => _goToPage(_currentPage + 1) : null,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 30 : 36, minHeight: 36),
          tooltip: 'Pagina successiva',
        ),
        if (!compact)
          IconButton(
            icon: const Icon(Icons.last_page, color: Colors.white, size: 22),
            onPressed: _currentPage < _totalPages ? () => _goToPage(_totalPages) : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'Ultima pagina',
          ),
      ],
    );
  }

  Widget _buildZoomControls({bool compact = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(Icons.zoom_out, color: Colors.white, size: compact ? 18 : 22),
          onPressed: _zoomOut,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 28 : 36, minHeight: 36),
          tooltip: 'Zoom out',
        ),
        Container(
          width: compact ? 40 : 55,
          height: 26,
          decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(4)),
          alignment: Alignment.center,
          child: Text('${(_zoomLevel * 100).toInt()}%',
              style: TextStyle(color: Colors.white, fontSize: compact ? 9 : 11, fontWeight: FontWeight.w600)),
        ),
        IconButton(
          icon: Icon(Icons.zoom_in, color: Colors.white, size: compact ? 18 : 22),
          onPressed: _zoomIn,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 28 : 36, minHeight: 36),
          tooltip: 'Zoom in',
        ),
        IconButton(
          icon: Icon(Icons.refresh, color: Colors.white, size: compact ? 16 : 20),
          onPressed: _resetZoom,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 28 : 36, minHeight: 36),
          tooltip: 'Reset zoom',
        ),
      ],
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 64),
          const SizedBox(height: 16),
          Text(_errorMessage ?? 'Errore PDF', style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: widget.onClosePressed ?? () => Navigator.pop(context),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _loadTimer?.cancel();
    _isDisposed = true;
    _pdfController?.dispose();
    _pageController.dispose();
    super.dispose();
  }
}