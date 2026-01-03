// lib/services/pdf_real_extractor_windows.dart
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

class PdfRealExtractorWindows {

  // Estrai sommario REALE da PDF usando approcci multipli
  Future<List<Map<String, dynamic>>> extractRealOutlineFromPdf(File pdfFile) async {
    debugPrint('🔍 Estrazione REALE da PDF: ${pdfFile.path}');

    final List<Map<String, dynamic>> allSections = [];

    try {
      // APPROCCIO 1: Analisi struttura PDF binaria
      final binarySections = await _extractFromBinaryAnalysis(pdfFile);
      allSections.addAll(binarySections);

      // APPROCCIO 2: Analisi contenuto testuale
      if (allSections.length < 3) { // Se pochi risultati
        final textSections = await _extractFromTextAnalysis(pdfFile);
        allSections.addAll(textSections);
      }

      // APPROCCIO 3: Pattern di pagina comune
      final pageSections = _extractPagePatterns(pdfFile);
      allSections.addAll(pageSections);

      // Ordina e filtra duplicati
      final uniqueSections = _deduplicateAndSort(allSections);

      debugPrint('✅ Sezioni estratte: ${uniqueSections.length}');
      return uniqueSections;

    } catch (e) {
      debugPrint('❌ Errore estrazione: $e');
      return _generateFallbackOutline(pdfFile);
    }
  }

  // APPROCCIO 1: Analisi binaria del PDF
  Future<List<Map<String, dynamic>>> _extractFromBinaryAnalysis(File pdfFile) async {
    final List<Map<String, dynamic>> sections = [];

    try {
      final bytes = await pdfFile.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);

      // Cerca pattern specifici di struttura PDF
      final patterns = [
        // Pattern per bookmark/outline
        RegExp(r'/Title\s*\(([^)]+)\)', caseSensitive: false),
        RegExp(r'/Outlines\s*/.*?/Title\s*\(([^)]+)\)', caseSensitive: false),
        RegExp(r'/Bookmark\s*\(([^)]+)\)', caseSensitive: false),

        // Pattern per riferimenti a pagina
        RegExp(r'/Page\s*(\d+).*?/Title\s*\(([^)]+)\)', caseSensitive: false),
        RegExp(r'/Dest\s*\[.*?/Page\s*(\d+).*?/Title\s*\(([^)]+)\)', caseSensitive: false),

        // Pattern per numeri di pagina
        RegExp(r'/Parent\s+(\d+).*?/Count\s+(\d+)', caseSensitive: false),
      ];

      for (final pattern in patterns) {
        final matches = pattern.allMatches(text);
        for (final match in matches) {
          String? title;
          int? pageNumber;

          if (match.groupCount >= 2) {
            title = match.group(2);
            pageNumber = int.tryParse(match.group(1) ?? '1');
          } else if (match.groupCount >= 1) {
            title = match.group(1);
            pageNumber = 1;
          }

          if (title != null && title.isNotEmpty) {
            final cleanedTitle = _cleanPdfText(title);
            if (cleanedTitle.length > 2 && cleanedTitle.length < 100) {
              sections.add({
                'titolo': cleanedTitle,
                'pagina': pageNumber ?? 1,
                'livello': _determineLevelFromTitle(cleanedTitle),
                'tipo': 'binary_analysis',
                'fonte': 'struttura_pdf',
              });
            }
          }
        }
      }

      debugPrint('📊 Analisi binaria: ${sections.length} sezioni');
      return sections;

    } catch (e) {
      debugPrint('⚠️ Errore analisi binaria: $e');
      return [];
    }
  }

  // APPROCCIO 2: Analisi contenuto testuale
  Future<List<Map<String, dynamic>>> _extractFromTextAnalysis(File pdfFile) async {
    final List<Map<String, dynamic>> sections = [];

    try {
      // Leggi come testo (funziona per PDF semplici)
      final bytes = await pdfFile.readAsBytes();
      String text = utf8.decode(bytes, allowMalformed: true);

      // Filtra caratteri non stampabili ma mantieni formattazione
      text = text.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), ' ');
      text = text.replaceAll(RegExp(r'\s+'), ' ');

      // Cerca pattern di titoli
      final lines = text.split('\n');
      int currentPage = 1;
      int lineCounter = 0;

      for (final line in lines) {
        final trimmed = line.trim();
        lineCounter++;

        // Ogni 50 linee, considera una nuova pagina (approssimativo)
        if (lineCounter % 50 == 0) {
          currentPage++;
        }

        // Pattern per identificare titoli
        if (_isPotentialTitle(trimmed)) {
          final level = _determineTitleLevel(trimmed);
          final cleanedTitle = _cleanTitle(trimmed);

          if (cleanedTitle.isNotEmpty) {
            sections.add({
              'titolo': cleanedTitle,
              'pagina': currentPage,
              'livello': level,
              'tipo': 'text_analysis',
              'fonte': 'contenuto_testo',
            });

            // Se trovato un titolo, incrementa pagina
            if (level == 1) {
              currentPage++;
            }
          }
        }

        // Cerca esplicitamente "Pagina X" o "Page X"
        final pageMatch = RegExp(r'(?:Pagina|Page)\s+(\d+)', caseSensitive: false).firstMatch(trimmed);
        if (pageMatch != null) {
          currentPage = int.tryParse(pageMatch.group(1)!) ?? currentPage;
        }
      }

      debugPrint('📄 Analisi testo: ${sections.length} titoli');
      return sections;

    } catch (e) {
      debugPrint('⚠️ Errore analisi testo: $e');
      return [];
    }
  }

  // APPROCCIO 3: Estrai pattern di pagina
  List<Map<String, dynamic>> _extractPagePatterns(File pdfFile) {
    final List<Map<String, dynamic>> sections = [];

    try {
      final fileName = p.basenameWithoutExtension(pdfFile.path);
      final fileSize = pdfFile.lengthSync();

      // Crea struttura base basata su dimensione
      final estimatedPages = (fileSize / 50000).ceil(); // ~50KB per pagina

      if (estimatedPages > 0) {
        sections.add({
          'titolo': 'Documento: $fileName',
          'pagina': 1,
          'livello': 1,
          'tipo': 'generato',
          'fonte': 'metadati',
        });

        // Aggiungi pagine stimate
        for (int i = 1; i <= estimatedPages && i <= 10; i++) {
          sections.add({
            'titolo': 'Pagina $i',
            'pagina': i,
            'livello': 2,
            'tipo': 'generato',
            'fonte': 'stima',
          });
        }

        if (estimatedPages > 10) {
          sections.add({
            'titolo': '... e altre ${estimatedPages - 10} pagine',
            'pagina': estimatedPages,
            'livello': 2,
            'tipo': 'generato',
            'fonte': 'stima',
          });
        }
      }

      return sections;

    } catch (e) {
      return [];
    }
  }

  // ANALIZZA E ESPORTI I RISULTATI IN FORMATO UTILE
  Future<Map<String, dynamic>> analyzeAndExport(File pdfFile) async {
    final startTime = DateTime.now();

    try {
      // 1. Estrai sommario
      final sections = await extractRealOutlineFromPdf(pdfFile);

      // 2. Analizza metadati
      final metadata = await _analyzeMetadata(pdfFile);

      // 3. Calcola statistiche
      final stats = _calculateStats(sections);

      // 4. Prepara per esportazione CSV
      final csvData = _prepareForCsv(sections, pdfFile);

      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      return {
        'successo': true,
        'file': pdfFile.path,
        'nome_file': p.basename(pdfFile.path),
        'sezioni_trovate': sections.length,
        'livelli_distinti': stats['distinct_levels'],
        'pagine_coperte': stats['pages_covered'],
        'metadata': metadata,
        'sezioni': sections,
        'csv_data': csvData,
        'tempo_elaborazione': '${duration.inSeconds}.${duration.inMilliseconds % 1000}s',
        'data_analisi': DateTime.now().toIso8601String(),
      };

    } catch (e) {
      return {
        'successo': false,
        'errore': e.toString(),
        'file': pdfFile.path,
        'data_analisi': DateTime.now().toIso8601String(),
      };
    }
  }

  // METODI DI SUPPORTO
  bool _isPotentialTitle(String text) {
    if (text.isEmpty || text.length > 150) return false;

    // Pattern per titoli
    final titlePatterns = [
      // Numerazione: 1., 1.1, 1.1.1
      RegExp(r'^\d+[\.\)]\s+'),
      RegExp(r'^\d+\.\d+\s+'),
      RegExp(r'^\d+\.\d+\.\d+\s+'),

      // Numeri romani: I., II., III.
      RegExp(r'^[IVXLCDM]+[\.\)]\s+'),

      // Lettere: A., B., C.
      RegExp(r'^[A-Z][\.\)]\s+'),

      // Capitoli/Sezioni
      RegExp(r'^(CAPITOLO|CHAPTER|SEZIONE|PARTE|APPENDICE|APPENDIX)\s+\d+', caseSensitive: false),
      RegExp(r'^(INTRODUZIONE|INTRODUCTION|CONCLUSIONE|CONCLUSION|BIBLIOGRAFIA|BIBLIOGRAPHY)', caseSensitive: false),

      // Tutto maiuscolo e di lunghezza media
      RegExp(r'^[A-Z][A-Z\s]{5,}[A-Z]$'),
    ];

    for (final pattern in titlePatterns) {
      if (pattern.hasMatch(text)) {
        return true;
      }
    }

    // Breve testo in maiuscolo
    if (text.length < 80 && text.toUpperCase() == text) {
      return true;
    }

    return false;
  }

  int _determineTitleLevel(String title) {
    if (RegExp(r'^\d+\.\d+\.\d+').hasMatch(title)) return 3;
    if (RegExp(r'^\d+\.\d+').hasMatch(title)) return 2;
    if (RegExp(r'^\d+').hasMatch(title)) return 1;
    if (title.startsWith('APPENDICE')) return 1;
    if (title.toUpperCase() == title && title.length < 50) return 1;
    return 2;
  }

  String _cleanTitle(String title) {
    // Rimuovi numerazione iniziale
    String cleaned = title.replaceAll(RegExp(r'^(\d+[\.\)]?\s*)+'), '');
    cleaned = cleaned.replaceAll(RegExp(r'^([IVXLCDM]+[\.\)]?\s*)+'), '');
    cleaned = cleaned.replaceAll(RegExp(r'^([A-Z][\.\)]?\s*)+'), '');

    // Pulisci spazi extra
    cleaned = cleaned.trim();

    // Rimuovi parentesi e caratteri speciali
    cleaned = cleaned.replaceAll(RegExp(r'[\[\](){}]'), '');

    return cleaned.isNotEmpty ? cleaned : title;
  }

  String _cleanPdfText(String text) {
    // Decodifica caratteri PDF
    String cleaned = text
        .replaceAll(RegExp(r'\\(.)'), '\$1')
        .replaceAll(RegExp(r'\\\d{3}'), ' ')
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return cleaned;
  }

  int _determineLevelFromTitle(String title) {
    final dotCount = RegExp(r'\.').allMatches(title).length;
    return dotCount > 3 ? 3 : (dotCount + 1);
  }

  Future<Map<String, dynamic>> _analyzeMetadata(File pdfFile) async {
    try {
      final stats = pdfFile.statSync();

      return {
        'nome': p.basename(pdfFile.path),
        'dimensione': stats.size,
        'dimensione_kb': (stats.size / 1024).toStringAsFixed(1),
        'dimensione_mb': (stats.size / (1024 * 1024)).toStringAsFixed(2),
        'data_modifica': stats.modified.toLocal().toString(),
        'tipo_mime': 'application/pdf',
        'percorso': pdfFile.path,
      };
    } catch (e) {
      return {'errore': e.toString()};
    }
  }

  Map<String, dynamic> _calculateStats(List<Map<String, dynamic>> sections) {
    final levels = sections.map((s) => s['livello'] as int).toSet();
    final pages = sections.map((s) => s['pagina'] as int).toSet();

    return {
      'distinct_levels': levels.length,
      'max_level': levels.isNotEmpty ? levels.reduce((a, b) => a > b ? a : b) : 1,
      'pages_covered': pages.length,
      'max_page': pages.isNotEmpty ? pages.reduce((a, b) => a > b ? a : b) : 1,
      'total_sections': sections.length,
    };
  }

  List<List<dynamic>> _prepareForCsv(List<Map<String, dynamic>> sections, File pdfFile) {
    final csvData = <List<dynamic>>[];

    // Intestazione
    csvData.add(['Titolo', 'Pagina', 'Livello', 'Tipo', 'Fonte', 'File PDF', 'Data Estrazione']);

    // Dati
    for (final section in sections) {
      csvData.add([
        section['titolo'],
        section['pagina'],
        section['livello'],
        section['tipo'] ?? 'sconosciuto',
        section['fonte'] ?? 'sconosciuta',
        pdfFile.path,
        DateTime.now().toIso8601String(),
      ]);
    }

    return csvData;
  }

  List<Map<String, dynamic>> _deduplicateAndSort(List<Map<String, dynamic>> sections) {
    // Rimuovi duplicati basati su titolo e pagina
    final uniqueMap = <String, Map<String, dynamic>>{};

    for (final section in sections) {
      final key = '${section['titolo']}_${section['pagina']}';
      if (!uniqueMap.containsKey(key) ||
          (section['tipo'] == 'binary_analysis' && uniqueMap[key]!['tipo'] != 'binary_analysis')) {
        uniqueMap[key] = section;
      }
    }

    // Ordina per pagina e livello
    final sorted = uniqueMap.values.toList();
    sorted.sort((a, b) {
      final pageCompare = (a['pagina'] as int).compareTo(b['pagina'] as int);
      if (pageCompare != 0) return pageCompare;
      return (a['livello'] as int).compareTo(b['livello'] as int);
    });

    return sorted;
  }

  List<Map<String, dynamic>> _generateFallbackOutline(File pdfFile) {
    final fileName = p.basenameWithoutExtension(pdfFile.path);

    return [
      {
        'titolo': '📄 $fileName',
        'pagina': 1,
        'livello': 1,
        'tipo': 'fallback',
        'fonte': 'sistema',
      },
      {
        'titolo': '⚠️ Estrazione limitata su Windows',
        'pagina': 1,
        'livello': 2,
        'tipo': 'fallback',
        'fonte': 'sistema',
      },
      {
        'titolo': '💡 Usa PDF con struttura chiara',
        'pagina': 1,
        'livello': 3,
        'tipo': 'fallback',
        'fonte': 'sistema',
      },
    ];
  }

  // Genera sommario HTML per visualizzazione
  String generateHtmlOutline(List<Map<String, dynamic>> sections) {
    final buffer = StringBuffer();
    buffer.writeln('<!DOCTYPE html>');
    buffer.writeln('<html><head><meta charset="UTF-8"><title>Sommario PDF</title>');
    buffer.writeln('<style>');
    buffer.writeln('body { font-family: Arial, sans-serif; margin: 20px; }');
    buffer.writeln('.level1 { font-weight: bold; font-size: 16px; margin-top: 10px; }');
    buffer.writeln('.level2 { font-weight: bold; font-size: 14px; margin-left: 20px; }');
    buffer.writeln('.level3 { font-size: 13px; margin-left: 40px; }');
    buffer.writeln('.page { color: #666; font-size: 12px; }');
    buffer.writeln('</style>');
    buffer.writeln('</head><body>');
    buffer.writeln('<h1>📋 Sommario Esteso</h1>');

    for (final section in sections) {
      final level = section['livello'] as int;
      final className = 'level$level';

      buffer.writeln('<div class="$className">');
      buffer.writeln('<span>${section['titolo']}</span>');
      buffer.writeln('<span class="page"> - Pagina ${section['pagina']}</span>');
      buffer.writeln('</div>');
    }

    buffer.writeln('</body></html>');
    return buffer.toString();
  }
}