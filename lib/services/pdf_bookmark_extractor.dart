// lib/services/pdf_bookmark_extractor.dart
// VERSIONE STATICA PER ACCESSO DIRETTO

import 'dart:io';
import 'package:pdfrx/pdfrx.dart';

class PdfBookmarkItem {
  final String title;
  final int pageNumber;
  final int level;

  PdfBookmarkItem({
    required this.title,
    required this.pageNumber,
    required this.level,
  });
}

class PdfBookmarkExtractor {
  /// Estrae i segnalibri in modo statico usando pdfrx
  static Future<List<PdfBookmarkItem>> extractBookmarks(String pdfPath) async {
    final List<PdfBookmarkItem> result = [];

    try {
      print('📚 Estrazione segnalibri (pdfrx)...');

      final file = File(pdfPath);
      if (!await file.exists()) return [];

      // Usa openFile invece di openData per efficienza
      final document = await PdfDocument.openFile(pdfPath);
      
      final outline = await document.loadOutline();

      if (outline != null && outline.isNotEmpty) {
        void traverse(PdfOutlineNode node, int level) {
          int page = (node.dest?.pageNumber ?? 0) + 1;

          result.add(PdfBookmarkItem(
            title: node.title,
            pageNumber: page,
            level: level,
          ));

          for (final child in node.children) {
            traverse(child, level + 1);
          }
        }

        // Itera sui nodi radice
        for (final node in outline) {
          traverse(node, 0);
        }
      }

      await document.dispose();
      print('✅ Estratti ${result.length} segnalibri');
      return result;

    } catch (e) {
      print('❌ Errore durante l\'estrazione segnalibri: $e');
      return [];
    }
  }
}
