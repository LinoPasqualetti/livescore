// lib/pdf_extractor/pdf_extractor_service.dart
import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../models/pdf_page.dart';
import '../models/pdf_table.dart';
import '../models/extraction_result.dart';
import 'pdf_parser.dart';
import 'table_detector.dart';
import 'text_processor.dart';
import 'csv_generator.dart';

class PdfExtractorService {
  static final PdfExtractorService _instance = PdfExtractorService._internal();
  factory PdfExtractorService() => _instance;
  PdfExtractorService._internal();

  final PdfParser _pdfParser = PdfParser();
  final TableDetector _tableDetector = TableDetector();
  final TextProcessor _textProcessor = TextProcessor();
  final CsvGenerator _csvGenerator = CsvGenerator();

  // 🔥 METODO PRINCIPALE: Estrai dati da PDF
  Future<ExtractionResult> extractFromPdf(
      String pdfPath, {
        ExtractionConfig config = const ExtractionConfig(),
      }) async {
    final stopwatch = Stopwatch()..start();
    final extractionDate = DateTime.now();

    debugPrint('\n📄 INIZIO ESTRAZIONE DA PDF');
    debugPrint('📁 File: $pdfPath');
    debugPrint('⚙️ Configurazione: $config');

    try {
      // 1. Leggi PDF
      debugPrint('1️⃣ Lettura PDF...');
      final pdfBytes = await File(pdfPath).readAsBytes();
      final pdfDocument = PdfDocument(inputBytes: pdfBytes);

      // 2. Estrai pagine
      debugPrint('2️⃣ Estrazione pagine...');
      final List<PdfPage> pages = [];
      final List<PdfTable> allTables = [];
      final List<String> allText = [];

      int totalRows = 0;
      int totalColumns = 0;
      final List<String> warnings = [];
      final List<String> errors = [];

      for (int i = 0; i < pdfDocument.pages.count; i++) {
        try {
          debugPrint('   📄 Pagina ${i + 1}/${pdfDocument.pages.count}');

          final page = pdfDocument.pages[i];

          // Estrai testo grezzo
          final pageText = _extractTextFromPage(page);

          // Processa testo
          final processedText = _textProcessor.processPageText(pageText);

          // Rileva tabelle
          final tables = await _tableDetector.detectTables(
            pageText,
            pageNumber: i + 1,
            config: config.tableDetection,
          );

          allTables.addAll(tables);

          // Aggiorna statistiche
          for (final table in tables) {
            totalRows += table.rowCount;
            totalColumns = math.max(totalColumns, table.columnCount);
          }

          // Crea oggetto pagina
          final pdfPage = PdfPage(
            pageNumber: i + 1,
            rawText: pageText,
            tables: tables,
            paragraphs: processedText.paragraphs,
            pageSize: Size(
              page.size.width,
              page.size.height,
            ),
          );

          pages.add(pdfPage);
          allText.addAll(processedText.paragraphs);

        } catch (e) {
          errors.add('Errore pagina ${i + 1}: $e');
          debugPrint('❌ Errore pagina ${i + 1}: $e');
        }
      }

      // 3. Genera CSV
      String? csvOutputPath;
      if (config.generateCsv && allTables.isNotEmpty) {
        debugPrint('3️⃣ Generazione CSV...');
        csvOutputPath = await _csvGenerator.generateCsvFromTables(
          allTables,
          pdfPath: pdfPath,
          config: config.csvConfig,
        );
      }

      // 4. Crea risultato
      final stats = ExtractionStats(
        totalPages: pdfDocument.pages.count,
        tablesFound: allTables.length,
        rowsExtracted: totalRows,
        columnsFound: totalColumns,
        extractionTime: stopwatch.elapsed,
        warnings: warnings,
        errors: errors,
      );

      final result = ExtractionResult(
        pdfPath: pdfPath,
        extractionDate: extractionDate,
        pages: pages,
        allTables: allTables,
        allText: allText,
        stats: stats,
        csvOutputPath: csvOutputPath,
      );

      debugPrint('\n✅ ESTRAZIONE COMPLETATA');
      debugPrint('📊 Statistiche:');
      debugPrint('   - Pagine: ${stats.totalPages}');
      debugPrint('   - Tabelle trovate: ${stats.tablesFound}');
      debugPrint('   - Righe estratte: ${stats.rowsExtracted}');
      debugPrint('   - Colonne: ${stats.columnsFound}');
      debugPrint('   - Tempo: ${stats.extractionTime}');
      if (csvOutputPath != null) {
        debugPrint('   - CSV generato: $csvOutputPath');
      }

      pdfDocument.dispose();
      return result;

    } catch (e, stackTrace) {
      debugPrint('❌ ERRORE ESTRAZIONE PDF: $e');
      debugPrint('Stack trace: $stackTrace');

      return ExtractionResult(
        pdfPath: pdfPath,
        extractionDate: extractionDate,
        pages: [],
        allTables: [],
        allText: [],
        stats: ExtractionStats(
          totalPages: 0,
          tablesFound: 0,
          rowsExtracted: 0,
          columnsFound: 0,
          extractionTime: stopwatch.elapsed,
          errors: ['Errore generale: $e'],
        ),
      );
    }
  }

  // 🔥 METODO ALTERNATIVO: Estrai solo testo
  Future<ExtractionResult> extractTextOnly(
      String pdfPath, {
        bool preserveFormatting = true,
      }) async {
    final stopwatch = Stopwatch()..start();

    try {
      final pdfBytes = await File(pdfPath).readAsBytes();
      final pdfDocument = PdfDocument(inputBytes: pdfBytes);

      final List<String> allText = [];
      int totalPages = pdfDocument.pages.count;

      for (int i = 0; i < totalPages; i++) {
        final page = pdfDocument.pages[i];
        final pageText = _extractTextFromPage(page);

        if (preserveFormatting) {
          // Mantieni paragrafi
          final paragraphs = pageText.split('\n\n');
          allText.addAll(paragraphs.where((p) => p.trim().isNotEmpty));
        } else {
          // Testo semplice
          allText.add(pageText.trim());
        }
      }

      final stats = ExtractionStats(
        totalPages: totalPages,
        tablesFound: 0,
        rowsExtracted: 0,
        columnsFound: 0,
        extractionTime: stopwatch.elapsed,
      );

      pdfDocument.dispose();

      return ExtractionResult(
        pdfPath: pdfPath,
        extractionDate: DateTime.now(),
        pages: [],
        allTables: [],
        allText: allText,
        stats: stats,
      );

    } catch (e) {
      debugPrint('❌ Errore estrazione testo: $e');
      return ExtractionResult(
        pdfPath: pdfPath,
        extractionDate: DateTime.now(),
        pages: [],
        allTables: [],
        allText: [],
        stats: ExtractionStats(
          totalPages: 0,
          tablesFound: 0,
          rowsExtracted: 0,
          columnsFound: 0,
          extractionTime: stopwatch.elapsed,
          errors: ['Errore estrazione testo: $e'],
        ),
      );
    }
  }

  // 🔥 METODO: Estrai tabelle specifiche
  Future<List<PdfTable>> extractTablesWithPattern(
      String pdfPath,
      List<String> headerPatterns, {
        int minColumns = 2,
      }) async {
    try {
      final result = await extractFromPdf(pdfPath);

      return result.allTables.where((table) {
        // Verifica se la tabella ha intestazioni che corrispondono ai pattern
        for (final header in table.headers) {
          for (final pattern in headerPatterns) {
            if (header.toLowerCase().contains(pattern.toLowerCase())) {
              return table.columnCount >= minColumns;
            }
          }
        }
        return false;
      }).toList();

    } catch (e) {
      debugPrint('❌ Errore estrazione tabelle con pattern: $e');
      return [];
    }
  }

  // 🔥 METODO: Converti direttamente a CSV
  Future<String?> convertPdfToCsv(
      String pdfPath, {
        CsvConfig csvConfig = const CsvConfig(),
      }) async {
    try {
      final result = await extractFromPdf(
        pdfPath,
        config: ExtractionConfig(
          generateCsv: true,
          csvConfig: csvConfig,
        ),
      );

      return result.csvOutputPath;
    } catch (e) {
      debugPrint('❌ Errore conversione PDF to CSV: $e');
      return null;
    }
  }

  // 🔥 METODO: Estrai immagini da PDF (opzionale)
  Future<List<String>> extractImagesFromPdf(String pdfPath) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final pdfBytes = await File(pdfPath).readAsBytes();
      final pdfDocument = PdfDocument(inputBytes: pdfBytes);

      final List<String> imagePaths = [];

      for (int i = 0; i < pdfDocument.pages.count; i++) {
        final page = pdfDocument.pages[i];
        final images = page.extractImages();

        for (int j = 0; j < images.length; j++) {
          final image = images[j];
          final imageBytes = image.imageBytes;

          if (imageBytes != null && imageBytes.isNotEmpty) {
            final imagePath = p.join(
              tempDir.path,
              '${p.basenameWithoutExtension(pdfPath)}_page${i + 1}_img${j + 1}.png',
            );

            await File(imagePath).writeAsBytes(imageBytes);
            imagePaths.add(imagePath);
          }
        }
      }

      pdfDocument.dispose();
      return imagePaths;
    } catch (e) {
      debugPrint('❌ Errore estrazione immagini: $e');
      return [];
    }
  }

  // 🔥 METODO: Analizza struttura PDF
  Future<PdfStructure> analyzePdfStructure(String pdfPath) async {
    final stopwatch = Stopwatch()..start();

    try {
      final pdfBytes = await File(pdfPath).readAsBytes();
      final pdfDocument = PdfDocument(inputBytes: pdfBytes);

      final List<PageStructure> pagesStructure = [];

      for (int i = 0; i < pdfDocument.pages.count; i++) {
        final page = pdfDocument.pages[i];
        final pageText = _extractTextFromPage(page);

        // Analizza struttura pagina
        final lines = pageText.split('\n');
        final paragraphs = pageText.split('\n\n');

        // Conta elementi
        int wordCount = pageText.split(RegExp(r'\s+')).length;
        int lineCount = lines.length;
        int paragraphCount = paragraphs.length;

        // Stima presenza tabelle (basata su pattern)
        bool hasTablePattern = _hasTablePattern(pageText);

        pagesStructure.add(PageStructure(
          pageNumber: i + 1,
          wordCount: wordCount,
          lineCount: lineCount,
          paragraphCount: paragraphCount,
          hasTablePattern: hasTablePattern,
          dimensions: '${page.size.width.toInt()}x${page.size.height.toInt()}',
        ));
      }

      pdfDocument.dispose();

      return PdfStructure(
        pdfPath: pdfPath,
        totalPages: pdfDocument.pages.count,
        pages: pagesStructure,
        analysisTime: stopwatch.elapsed,
      );

    } catch (e) {
      debugPrint('❌ Errore analisi struttura PDF: $e');
      return PdfStructure(
        pdfPath: pdfPath,
        totalPages: 0,
        pages: [],
        analysisTime: stopwatch.elapsed,
        error: e.toString(),
      );
    }
  }

  // 🔥 METODO: Estrai metadati PDF
  Future<PdfMetadata> extractPdfMetadata(String pdfPath) async {
    try {
      final pdfBytes = await File(pdfPath).readAsBytes();
      final pdfDocument = PdfDocument(inputBytes: pdfBytes);

      final metadata = PdfMetadata(
        fileName: p.basename(pdfPath),
        fileSize: await File(pdfPath).length(),
        pageCount: pdfDocument.pages.count,
        creationDate: pdfDocument.documentInformation.creationDate,
        modificationDate: pdfDocument.documentInformation.modificationDate,
        author: pdfDocument.documentInformation.author,
        title: pdfDocument.documentInformation.title,
        subject: pdfDocument.documentInformation.subject,
        keywords: pdfDocument.documentInformation.keywords,
        producer: pdfDocument.documentInformation.producer,
        creator: pdfDocument.documentInformation.creator,
      );

      pdfDocument.dispose();
      return metadata;

    } catch (e) {
      debugPrint('❌ Errore estrazione metadati: $e');
      return PdfMetadata(fileName: p.basename(pdfPath));
    }
  }

  // ============ METODI PRIVATI ============

  String _extractTextFromPage(PdfPage page) {
    try {
      return page.extractText();
    } catch (e) {
      debugPrint('⚠️ Errore estrazione testo pagina: $e');
      return '';
    }
  }

  bool _hasTablePattern(String text) {
    // Pattern comuni per tabelle
    final tablePatterns = [
      RegExp(r'\|\s*[^\|]+\s*\|'),  // Pipe separators
      RegExp(r'\+[-]+\+'),          // Border patterns
      RegExp(r'\s{2,}[^\s]'),       // Multiple spaces as separators
      RegExp(r'\t+[^\t]'),          // Tabs as separators
    ];

    for (final pattern in tablePatterns) {
      if (pattern.hasMatch(text)) {
        return true;
      }
    }

    return false;
  }
}

// ============ CLASSI DI CONFIGURAZIONE ============

class ExtractionConfig {
  final bool extractText;
  final bool detectTables;
  final bool generateCsv;
  final TableDetectionConfig tableDetection;
  final CsvConfig csvConfig;
  final bool extractImages;
  final bool preserveFormatting;

  const ExtractionConfig({
    this.extractText = true,
    this.detectTables = true,
    this.generateCsv = true,
    this.tableDetection = const TableDetectionConfig(),
    this.csvConfig = const CsvConfig(),
    this.extractImages = false,
    this.preserveFormatting = true,
  });

  @override
  String toString() {
    return 'ExtractionConfig('
        'extractText: $extractText, '
        'detectTables: $detectTables, '
        'generateCsv: $generateCsv, '
        'extractImages: $extractImages'
        ')';
  }
}

class TableDetectionConfig {
  final double minConfidence;
  final int minRows;
  final int minColumns;
  final bool detectHeaders;
  final List<String> knownHeaders;
  final bool mergeAdjacentTables;

  const TableDetectionConfig({
    this.minConfidence = 0.7,
    this.minRows = 2,
    this.minColumns = 2,
    this.detectHeaders = true,
    this.knownHeaders = const [],
    this.mergeAdjacentTables = true,
  });
}

class CsvConfig {
  final String separator;
  final bool includeHeaders;
  final bool escapeSpecialChars;
  final String encoding;
  final bool addBom;
  final String dateFormat;

  const CsvConfig({
    this.separator = ';',
    this.includeHeaders = true,
    this.escapeSpecialChars = true,
    this.encoding = 'utf-8',
    this.addBom = true,
    this.dateFormat = 'dd/MM/yyyy',
  });
}

// ============ MODELLI AGGIUNTIVI ============

class PdfStructure {
  final String pdfPath;
  final int totalPages;
  final List<PageStructure> pages;
  final Duration analysisTime;
  final String? error;

  PdfStructure({
    required this.pdfPath,
    required this.totalPages,
    required this.pages,
    required this.analysisTime,
    this.error,
  });
}

class PageStructure {
  final int pageNumber;
  final int wordCount;
  final int lineCount;
  final int paragraphCount;
  final bool hasTablePattern;
  final String dimensions;

  PageStructure({
    required this.pageNumber,
    required this.wordCount,
    required this.lineCount,
    required this.paragraphCount,
    required this.hasTablePattern,
    required this.dimensions,
  });
}

class PdfMetadata {
  final String fileName;
  final int? fileSize;
  final int? pageCount;
  final DateTime? creationDate;
  final DateTime? modificationDate;
  final String? author;
  final String? title;
  final String? subject;
  final String? keywords;
  final String? producer;
  final String? creator;

  PdfMetadata({
    required this.fileName,
    this.fileSize,
    this.pageCount,
    this.creationDate,
    this.modificationDate,
    this.author,
    this.title,
    this.subject,
    this.keywords,
    this.producer,
    this.creator,
  });
}