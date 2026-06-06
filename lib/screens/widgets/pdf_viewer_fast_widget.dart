// lib/screens/widgets/pdf_viewer_fast_widget.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

class PdfViewerFastWidget extends StatefulWidget {
  final String pdfPath;
  final String? title;
  final int initialPage;
  final Color? backgroundColor;
  final VoidCallback? onClosePressed;

  const PdfViewerFastWidget({
    super.key,
    required this.pdfPath,
    this.title,
    this.initialPage = 1,
    this.backgroundColor,
    this.onClosePressed,
  });

  @override
  State<PdfViewerFastWidget> createState() => _PdfViewerFastWidgetState();
}

class _PdfViewerFastWidgetState extends State<PdfViewerFastWidget> {
  int _currentPage = 1;
  int _totalPages = 0;
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;
  double _zoomLevel = 1.0;
  final TextEditingController _pageController = TextEditingController();
  PDFViewController? _pdfViewController;

  @override
  void initState() {
    super.initState();
    _pageController.text = widget.initialPage.toString();
  }

  String _getFileName() {
    return widget.pdfPath.split('/').last.split('\\').last;
  }

  void _goToPage(int page) {
    if (_pdfViewController != null && page >= 1 && page <= _totalPages) {
      _pdfViewController!.setPage(page);
      setState(() {
        _currentPage = page;
        _pageController.text = page.toString();
      });
    }
  }

  void _zoomIn() {
    setState(() {
      _zoomLevel = (_zoomLevel + 0.2).clamp(0.5, 3.0);
    });
    _pdfViewController?.setZoom(_zoomLevel);
  }

  void _zoomOut() {
    setState(() {
      _zoomLevel = (_zoomLevel - 0.2).clamp(0.5, 3.0);
    });
    _pdfViewController?.setZoom(_zoomLevel);
  }

  void _resetZoom() {
    setState(() {
      _zoomLevel = 1.0;
    });
    _pdfViewController?.setZoom(1.0);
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
          if (!_hasError && _totalPages > 0)
            SafeArea(top: false, child: _buildBottomBar()),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Caricamento PDF...'),
          ],
        ),
      );
    }

    if (_hasError) {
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

    return PDFView(
      filePath: widget.pdfPath,
      enableSwipe: true,
      swipeHorizontal: false,
      autoSpacing: false,
      pageFling: true,
      pageSnap: true,
      defaultPage: widget.initialPage,
      zoomEnable: true,
      nightMode: false,
      onError: (error) {
        setState(() {
          _hasError = true;
          _errorMessage = error.toString();
          _isLoading = false;
        });
      },
      onPageChanged: (page, total) {
        setState(() {
          _currentPage = page;
          _totalPages = total ?? _totalPages;
          _pageController.text = page.toString();
        });
      },
      onPageLoaded: (page, total) {
        setState(() {
          _totalPages = total ?? 0;
          _isLoading = false;
        });
      },
      onViewCreated: (PDFViewController pdfViewController) {
        _pdfViewController = pdfViewController;
        if (widget.initialPage > 1) {
          Future.delayed(const Duration(milliseconds: 100), () {
            _pdfViewController?.setPage(widget.initialPage);
          });
        }
      },
    );
  }

  Widget _buildBottomBar() {
    final isPortrait = MediaQuery.of(context).orientation == Orientation.portrait;

    return Container(
      height: isPortrait ? 65 : 48,
      color: Colors.black87,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: isPortrait
          ? Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 16,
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
              _buildNavigationControls(compact: true),
              const VerticalDivider(color: Colors.white24, indent: 4, endIndent: 4),
              _buildZoomControls(compact: true),
            ],
          ),
        ],
      )
          : Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                widget.title ?? _getFileName(),
                style: const TextStyle(color: Colors.white54, fontSize: 11),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          _buildNavigationControls(),
          const SizedBox(width: 8),
          _buildZoomControls(),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildNavigationControls({bool compact = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact)
          IconButton(
            icon: const Icon(Icons.first_page, color: Colors.white, size: 20),
            onPressed: _currentPage > 1 ? () => _goToPage(1) : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: 'Prima pagina',
          ),
        IconButton(
          icon: Icon(Icons.chevron_left, color: Colors.white, size: compact ? 20 : 24),
          onPressed: _currentPage > 1 ? () => _goToPage(_currentPage - 1) : null,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 28 : 32, minHeight: 32),
          tooltip: 'Pagina precedente',
        ),
        Container(
          width: compact ? 35 : 42,
          height: 24,
          decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(4)),
          child: TextField(
            controller: _pageController,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: compact ? 10 : 12, fontWeight: FontWeight.bold),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
            onSubmitted: (value) => _goToPage(int.tryParse(value) ?? _currentPage),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('/ $_totalPages', style: TextStyle(color: Colors.white70, fontSize: compact ? 9 : 11)),
        ),
        IconButton(
          icon: Icon(Icons.chevron_right, color: Colors.white, size: compact ? 20 : 24),
          onPressed: _currentPage < _totalPages ? () => _goToPage(_currentPage + 1) : null,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 28 : 32, minHeight: 32),
          tooltip: 'Pagina successiva',
        ),
        if (!compact)
          IconButton(
            icon: const Icon(Icons.last_page, color: Colors.white, size: 20),
            onPressed: _currentPage < _totalPages ? () => _goToPage(_totalPages) : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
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
          icon: Icon(Icons.zoom_out, color: Colors.white, size: compact ? 18 : 20),
          onPressed: _zoomOut,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 28 : 32, minHeight: 32),
          tooltip: 'Zoom out',
        ),
        Container(
          width: compact ? 38 : 45,
          height: 24,
          decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(4)),
          alignment: Alignment.center,
          child: Text('${(_zoomLevel * 100).toInt()}%',
              style: TextStyle(color: Colors.white, fontSize: compact ? 9 : 10, fontWeight: FontWeight.w600)),
        ),
        IconButton(
          icon: Icon(Icons.zoom_in, color: Colors.white, size: compact ? 18 : 20),
          onPressed: _zoomIn,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 28 : 32, minHeight: 32),
          tooltip: 'Zoom in',
        ),
        IconButton(
          icon: Icon(Icons.refresh, color: Colors.white, size: compact ? 16 : 18),
          onPressed: _resetZoom,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(minWidth: compact ? 28 : 32, minHeight: 32),
          tooltip: 'Reset zoom',
        ),
      ],
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
}