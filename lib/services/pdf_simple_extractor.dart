// lib/services/pdf_simple_extractor.dart
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

class PdfSimpleExtractor {

  Future<List<Map<String, dynamic>>> extractOutlineFromPdf(File pdfFile) async {
    debugPrint('📄 Analisi PDF: ${pdfFile.path}');

    try {
      final fileName = p.basenameWithoutExtension(pdfFile.path);
      final fileSize = pdfFile.lengthSync();
      final stats = pdfFile.statSync();

      // Genera sommario basato su metadati
      return [
        {
          'titolo': 'Documento: $fileName',
          'pagina': 1,
          'livello': 1,
          'tipo': 'metadata',
          'file_fonte': pdfFile.path,
        },
        {
          'titolo': 'Dimensione: ${(fileSize / 1024).toStringAsFixed(1)} KB',
          'pagina': 1,
          'livello': 2,
          'tipo': 'metadata',
          'file_fonte': pdfFile.path,
        },
        {
          'titolo': 'Data modifica: ${stats.modified.toLocal().toString().substring(0, 16)}',
          'pagina': 1,
          'livello': 2,
          'tipo': 'metadata',
          'file_fonte': pdfFile.path,
        },
        {
          'titolo': '📄 File PDF caricato con successo',
          'pagina': 1,
          'livello': 3,
          'tipo': 'info',
          'file_fonte': pdfFile.path,
        },
        {
          'titolo': '💡 Per estrazione avanzata usa PDF con bookmark',
          'pagina': 1,
          'livello': 3,
          'tipo': 'suggerimento',
          'file_fonte': pdfFile.path,
        },
      ];

    } catch (e) {
      debugPrint('❌ Errore analisi PDF: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> analyzeFileMetadata(File pdfFile) async {
    try {
      final stats = pdfFile.statSync();
      final fileName = p.basename(pdfFile.path);

      return {
        'nome_file': fileName,
        'estensione': p.extension(pdfFile.path),
        'dimensione_bytes': stats.size,
        'dimensione_kb': (stats.size / 1024).toStringAsFixed(2),
        'dimensione_mb': (stats.size / (1024 * 1024)).toStringAsFixed(3),
        'data_modifica': stats.modified.toLocal().toString(),
        'data_accesso': stats.accessed.toLocal().toString(),
        'tipo': 'application/pdf',
        'percorso': pdfFile.path,
      };
    } catch (e) {
      return {'errore': e.toString()};
    }
  }
}