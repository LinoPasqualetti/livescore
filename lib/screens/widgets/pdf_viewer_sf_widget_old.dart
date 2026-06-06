// lib/screens/widgets/pdf_viewer_sf_widget.dart
// VERSIONE OTTIMIZZATA - ACCESSO DIRETTO SENZA NAVIGAZIONE

import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:csv/csv.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';

// MODELLO PER I SEGNALIBRI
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

  @override
  String toString() => '$title (pag. $pageNumber, liv.$level)';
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
  List<PdfBookmarkItem> _extractedBookmarks = [];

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
        _pdfController = PdfViewerController();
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
    if (_pdfViewerKey.currentState == null) return;
    _pdfViewerKey.currentState?.openBookmarkView();
  }

  // 🔴 VERSIONE OTTIMIZZATA - ESTRAZIONE DIRETTA SENZA NAVIGAZIONE
  Future<List<PdfBookmarkItem>> _extractBookmarksDirect(dynamic bookmark, int level) async {
    List<PdfBookmarkItem> items = [];

    try {
      // Ottieni titolo
      String title = '';
      try {
        if (bookmark.title != null) {
          title = bookmark.title.toString().trim();
        }
      } catch (e) {}

      // 🔥 OTTIENI IL NUMERO DI PAGINA DIRETTAMENTE - SENZA NAVIGARE!
      int pageNumber = 1;
      if (title.isNotEmpty && title != 'Segnalibro' && title != '') {
        try {
          // Metodo diretto: getPageNumber() esiste nei bookmark di Syncfusion
          if (bookmark.pageNumber != null) {
            pageNumber = bookmark.pageNumber;
          } else if (bookmark.destination != null) {
            // Alcuni PDF usano destination invece di pageNumber
            pageNumber = bookmark.destination.pageNumber;
          } else {
            // Fallback: usa getPageNumberFromDestination se disponibile
            pageNumber = await _getPageNumberFromDestination(bookmark);
          }

          // Validazione pagina
          if (pageNumber < 1) pageNumber = 1;
          if (_totalPages > 0 && pageNumber > _totalPages) pageNumber = _totalPages;

          print('   📌 Liv.$level: "$title" -> pag.$pageNumber (DIRETTO)');

        } catch (e) {
          print('   ⚠️ Impossibile leggere pagina per "$title": $e');
          pageNumber = 1;
        }
      }

      // Aggiungi il segnalibro corrente
      if (title.isNotEmpty && title != 'Segnalibro' && title != '') {
        items.add(PdfBookmarkItem(
          title: title,
          pageNumber: pageNumber,
          level: level,
        ));
      }

      // Estrai i figli ricorsivamente
      try {
        int childCount = 0;
        if (bookmark.count != null) {
          childCount = bookmark.count;
        } else if (bookmark.children != null) {
          childCount = bookmark.children.length;
        }

        if (childCount > 0) {
          for (int i = 0; i < childCount; i++) {
            try {
              dynamic child = bookmark[i] ?? bookmark.children?[i];
              if (child != null) {
                final childItems = await _extractBookmarksDirect(child, level + 1);
                items.addAll(childItems);
              }
            } catch (e) {
              // Silenzioso - non loggiamo ogni errore minore
            }
          }
        }
      } catch (e) {
        // Silenzioso
      }

    } catch (e) {
      print('❌ Errore estrazione bookmark: $e');
    }

    return items;
  }

  // Metodo helper per ottenere pagina da destination (se necessario)
  Future<int> _getPageNumberFromDestination(dynamic bookmark) async {
    try {
      // Alcune versioni di Syncfusion supportano getPageNumberFromDestination
      if (bookmark.destination != null) {
        if (bookmark.destination.pageNumber != null) {
          return bookmark.destination.pageNumber;
        }
        if (bookmark.destination.page != null) {
          return bookmark.destination.page;
        }
      }
      return 1;
    } catch (e) {
      return 1;
    }
  }

  // 🔴 FUNZIONE PRINCIPALE DI ESTRAZIONE (OTTIMIZZATA)
  Future<void> _extractAndSendBookmarks(PdfDocumentLoadedDetails details) async {
    try {
      final bookmarks = details.document.bookmarks;
      _extractedBookmarks = [];

      print('📚 Inizio estrazione segnalibri (MODO DIRETTO - senza navigazione)...');
      print('📊 Totale pagine documento: ${details.document.pages.count}');

      if (bookmarks.count > 0) {
        for (int i = 0; i < bookmarks.count; i++) {
          try {
            final bookmark = bookmarks[i];
            if (bookmark != null) {
              List<PdfBookmarkItem> items = await _extractBookmarksDirect(bookmark, 0);
              _extractedBookmarks.addAll(items);
            }
          } catch (e) {
            print('⚠️ Errore bookmark radice $i: $e');
          }
        }
      }

      print('📚 Totale segnalibri estratti: ${_extractedBookmarks.length}');
      print('⚡ Estrazione completata SENZA navigazione! (0 salti nel PDF)');

      if (_extractedBookmarks.isNotEmpty) {
        print('📋 PRIMI 5 SEGNALIBRI:');
        for (int i = 0; i < 5 && i < _extractedBookmarks.length; i++) {
          var b = _extractedBookmarks[i];
          print('   ${i+1}. "${b.title}" (pag.${b.pageNumber}, liv.${b.level})');
        }
      }

      if (widget.onBookmarksExtracted != null) {
        widget.onBookmarksExtracted!(_extractedBookmarks);
      }

    } catch (e) {
      print('❌ Errore estrazione segnalibri: $e');
    }
  }

  // Genera nome file per CSV
  String _generateFileName() {
    final fileName = _getFileName();
    final baseName = fileName.toLowerCase().endsWith('.pdf')
        ? fileName.substring(0, fileName.length - 4)
        : fileName;
    final date = DateTime.now();
    final dateStr = '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}_${date.hour.toString().padLeft(2, '0')}${date.minute.toString().padLeft(2, '0')}';
    final cleanBaseName = baseName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    return '${cleanBaseName}_segnalibri_$dateStr.csv';
  }

  // Esporta in CSV
  Future<void> _exportToCsv() async {
    if (_extractedBookmarks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nessun segnalibro trovato nel PDF'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      List<List<dynamic>> rows = [
        ['Titolo', 'Pagina', 'NumPag', 'Livello'],
      ];

      for (var bookmark in _extractedBookmarks) {
        rows.add([
          bookmark.title,
          bookmark.pageNumber,
          bookmark.pageNumber,
          bookmark.level
        ]);
      }

      String csv = const ListToCsvConverter().convert(rows);
      final suggestedName = _generateFileName();

      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Salva segnalibri come CSV',
        fileName: suggestedName,
        allowedExtensions: ['csv'],
        type: FileType.custom,
      );

      if (context.mounted) Navigator.pop(context);

      if (outputFile != null) {
        if (!outputFile.toLowerCase().endsWith('.csv')) outputFile += '.csv';
        final file = File(outputFile);
        await file.writeAsString(csv, encoding: utf8);
        _showExportSuccessDialog(outputFile);
      }

    } catch (e) {
      if (context.mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore esportazione: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showExportSuccessDialog(String filePath) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Esportazione completata'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('✅ Esportati ${_extractedBookmarks.length} segnalibri'),
            const SizedBox(height: 8),
            const Text('File salvato in:', style: TextStyle(fontWeight: FontWeight.bold)),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(filePath, style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CHIUDI'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Share.shareXFiles([XFile(filePath)], text: 'Segnalibri PDF');
            },
            icon: const Icon(Icons.share),
            label: const Text('CONDIVIDI'),
          ),
        ],
      ),
    );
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
    if (_isValidating) return const Center(child: CircularProgressIndicator());
    if (!_isValidPdf || _hasError) return _buildErrorWidget();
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

        // Estrai segnalibri DIRETTAMENTE (senza navigazione!)
        _extractAndSendBookmarks(details);

        // Vai alla pagina iniziale (se richiesta)
        if (widget.initialPage > 1) {
          Future.delayed(const Duration(milliseconds: 300), () {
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
                icon: Icon(
                  Icons.bookmark,
                  color: _extractedBookmarks.isNotEmpty ? Colors.amber : Colors.grey,
                  size: 18,
                ),
                onPressed: _isDocumentLoaded ? _showBookmarks : null,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                tooltip: 'Segnalibri (${_extractedBookmarks.length})',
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
            icon: Icon(
              Icons.bookmark,
              color: _extractedBookmarks.isNotEmpty ? Colors.amber : Colors.grey,
              size: 22,
            ),
            onPressed: _isDocumentLoaded ? _showBookmarks : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'Segnalibri (${_extractedBookmarks.length})',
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
        if (_extractedBookmarks.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(left: 4, right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.amber,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_extractedBookmarks.length}',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.save_alt, color: Colors.white70, size: 18),
          onPressed: _exportToCsv,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          tooltip: 'Salva segnalibri come CSV',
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
    _isDisposed = true;
    _pdfController?.dispose();
    _pageController.dispose();
    super.dispose();
  }
}