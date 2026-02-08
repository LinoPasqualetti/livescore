// C:\livescore\lib\services\pdf_analyzer_service.dart
import 'dart:io';
import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
// IMPORT ESSENZIALE - AGGIUNGI QUESTA RIGA
import 'pdf_real_extractor_windows.dart';

class PdfAnalyzerService {
  // Rimuovi il singleton pattern se non necessario
  PdfRealExtractorWindows? _pdfExtractor;

  bool get isInitialized => _pdfExtractor != null;

  /// Inizializza il servizio - RENDILO ASYNC
  Future<void> initialize() async {
    try {
      print('🔄 Inizializzazione PdfAnalyzerService...');
      _pdfExtractor = PdfRealExtractorWindows();
      print('✅ PdfAnalyzerService inizializzato');
    } catch (e) {
      print('❌ Errore inizializzazione PdfAnalyzerService: $e');
      rethrow;
    }
  }

  /// Analizza un PDF con gestione errori migliorata
  Future<Map<String, dynamic>> analyzePdf({
    required File pdfFile,
    String analysisMode = 'autonomo',
    void Function(String status)? onProgress,
  }) async {
    // CONTROLLA SE INIZIALIZZATO
    if (!isInitialized) {
      print('⚠️ PdfAnalyzerService non inizializzato, inizializzo ora...');
      await initialize();
    }

    if (!pdfFile.existsSync()) {
      return {
        'successo': false,
        'errore': 'Il file PDF non è più disponibile',
        'sezioni': [],
      };
    }

    print('🔍 Analisi PDF: ${pdfFile.path}');
    onProgress?.call('Avvio analisi PDF...');

    try {
      final stopwatch = Stopwatch()..start();

      // CONTROLLA SE _pdfExtractor È NULL
      if (_pdfExtractor == null) {
        throw Exception('Estrazione PDF non inizializzata');
      }

      onProgress?.call('Lettura struttura PDF...');

      final analysisResult = await _pdfExtractor!.analyzeAndExport(pdfFile);
      stopwatch.stop();

      print('📊 Risultato analisi: ${analysisResult['successo']}');
      print('📋 Sezioni trovate: ${analysisResult['sezioni']?.length ?? 0}');

      if (analysisResult['successo'] == true) {
        final sections = analysisResult['sezioni'] as List<Map<String, dynamic>>;

        // LOG DETTAGLIATO
        for (int i = 0; i < sections.length && i < 3; i++) {
          print('📖 Brano ${i + 1}: "${sections[i]['titolo']}" a pagina ${sections[i]['pagina']}');
        }

        onProgress?.call('✅ Trovati ${sections.length} brani');

        return {
          'successo': true,
          'sezioni': sections,
          'metadata': analysisResult['metadata'] ?? {},
          'pagine_coperte': analysisResult['pagine_coperte'] ?? 0,
          'tempo_elaborazione': stopwatch.elapsedMilliseconds,
          'report': _generateReport(analysisResult, analysisMode),
        };
      } else {
        final error = analysisResult['errore'] ?? 'Analisi fallita senza motivo specifico';
        print('❌ Errore analisi: $error');
        return {
          'successo': false,
          'errore': error,
          'sezioni': [],
        };
      }
    } catch (e, stack) {
      print('❌ Eccezione durante analisi PDF: $e');
      print('📋 Stack trace: $stack');
      return {
        'successo': false,
        'errore': 'Errore durante l\'analisi: $e',
        'sezioni': [],
      };
    }
  }

  /// Genera un report HTML
  Future<String?> generateHtmlOutline(List<Map<String, dynamic>> sections) async {
    try {
      // AGGIUNGI CONTROLLO NULL
      if (_pdfExtractor == null) {
        print('⚠️ _pdfExtractor è null, impossibile generare HTML');
        return null;
      }
      return _pdfExtractor!.generateHtmlOutline(sections);  // AGGIUNGI ! dopo il controllo
    } catch (e) {
      print('❌ Errore generazione HTML: $e');
      return null;
    }
  }

  /// Salva HTML su disco
  Future<File?> saveHtmlPreview(String htmlContent, {String? customName}) async {
    try {
      // USA getTemporaryDirectory() come per i PDF
      final dir = await getTemporaryDirectory();

      // (OPZIONALE) Crea sottocartella per organizzazione
      final summariesDir = Directory(p.join(dir.path, 'pdf_analisi'));
      if (!summariesDir.existsSync()) {
        await summariesDir.create(recursive: true);
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final filename = customName ?? 'sommario_$timestamp.html';
      final htmlPath = p.join(summariesDir.path, filename);
      final htmlFile = File(htmlPath);
      await htmlFile.writeAsString(htmlContent);

      print('💾 HTML salvato in cache app: $htmlPath');
      return htmlFile;
    } catch (e) {
      print('❌ Errore salvataggio HTML in cache: $e');
      return null;
    }
  }

  /// Genera report testuale
  String _generateReport(Map<String, dynamic> analysisResult, String mode) {
    // Gestione sicura dei dati
    final sectionsRaw = analysisResult['sezioni'];
    final metadataRaw = analysisResult['metadata'];

    // Verifica e cast sicuro
    final List<Map<String, dynamic>> sections = (sectionsRaw is List)
        ? (sectionsRaw as List).whereType<Map<String, dynamic>>().toList()
        : [];

    final Map<String, dynamic> metadata = (metadataRaw is Map<String, dynamic>)
        ? metadataRaw
        : <String, dynamic>{};

    String report = 'REPORT ANALISI PDF\n\n';
    report += 'File: ${metadata['nome'] ?? 'N/A'}\n';
    report += 'Dimensioni: ${metadata['dimensione_kb'] ?? 'N/A'} KB\n';
    report += 'Brani trovati: ${sections.length}\n';
    report += 'Pagine coperte: ${analysisResult['pagine_coperte'] is int ? analysisResult['pagine_coperte'] : 0}\n';
    report += 'Tempo elaborazione: ${analysisResult['tempo_elaborazione'] is String ? analysisResult['tempo_elaborazione'] : 'N/A'}\n\n';

    if (sections.isNotEmpty) {
      report += '🎵 BRANI IDENTIFICATI:\n';
      for (int i = 0; i < sections.length && i < 15; i++) {
        final section = sections[i];
        final page = section['pagina'] is int ? section['pagina'] : '?';
        final title = section['titolo'] is String ? section['titolo'] : 'Senza titolo';
        report += '  ${i + 1}. [Pag. $page] $title\n';
      }

      if (sections.length > 15) {
        report += '  ... e altri ${sections.length - 15} brani\n';
      }
    } else {
      report += '⚠️ Nessun brano identificato\n';
      report += 'Il PDF potrebbe non avere struttura outline o essere compresso.\n';
    }

    // Aggiungi info di debug se disponibili
    if (analysisResult['successo'] == false) {
      report += '\n❌ ERRORE: ${analysisResult['errore'] ?? 'Errore sconosciuto'}\n';
    }

    return report;
  }

  /// Filtra i brani per pagina specifica
  List<Map<String, dynamic>> filterByPage(List<Map<String, dynamic>> sections, int page) {
    return sections.where((section) {
      final sectionPage = int.tryParse(section['pagina'].toString()) ?? 0;
      return sectionPage == page;
    }).toList();
  }

  /// Cerca brani per parola chiave
  List<Map<String, dynamic>> searchInSections(List<Map<String, dynamic>> sections, String keyword) {
    if (keyword.isEmpty) return sections;

    final lowerKeyword = keyword.toLowerCase();
    return sections.where((section) {
      final title = section['titolo']?.toString().toLowerCase() ?? '';
      final desc = section['descrizione']?.toString().toLowerCase() ?? '';
      return title.contains(lowerKeyword) || desc.contains(lowerKeyword);
    }).toList();
  }

  /// Calcola statistiche sui brani estratti
  Map<String, dynamic> getSectionStatistics(List<Map<String, dynamic>> sections) {
    if (sections.isEmpty) {
      return {
        'total': 0,
        'pages': 0,
        'avg_per_page': 0,
        'title_length_avg': 0,
        'levels': {},
      };
    }

    final pages = sections.map((s) => s['pagina'].toString()).toSet();
    final titleLengths = sections.map((s) => (s['titolo']?.toString().length ?? 0)).toList();
    final levelCount = <String, int>{};

    for (final section in sections) {
      final level = section['livello'].toString();
      levelCount[level] = (levelCount[level] ?? 0) + 1;
    }

    final avgTitleLength = titleLengths.reduce((a, b) => a + b) / titleLengths.length;

    return {
      'total': sections.length,
      'pages': pages.length,
      'avg_per_page': sections.length / pages.length,
      'title_length_avg': avgTitleLength,
      'title_length_min': titleLengths.reduce((a, b) => a < b ? a : b),
      'title_length_max': titleLengths.reduce((a, b) => a > b ? a : b),
      'levels': levelCount,
    };
  }

  /// Verifica se un PDF è analizzabile
  Future<bool> isPdfAnalyzeable(File pdfFile) async {
    try {
      if (!pdfFile.existsSync()) return false;

      final size = pdfFile.lengthSync();
      if (size < 100) return false;
      if (size > 100 * 1024 * 1024) return false;

      final extension = p.extension(pdfFile.path).toLowerCase();
      return extension == '.pdf';
    } catch (e) {
      return false;
    }
  }
  // 1. Funzione per esportare CSV (come _exportToCsv)
  Future<File?> exportToCsv({
    required List<Map<String, dynamic>> sections,
    required String analysisMode,
    required String pdfFileName,
    String? customName,
  }) async {
    try {
      final dir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final filename = customName ?? 'export_${analysisMode}_$timestamp.csv';
      final csvPath = p.join(dir.path, filename);

      List<List<String>> csvData;

      switch (analysisMode) {
        case 'catalogo':
          csvData = _generateCsvFromCatalog(sections, pdfFileName);
          break;
        case 'autonomo':
          csvData = _generateCsvAutonomo(sections, pdfFileName);
          break;
        case 'vuoto':
          csvData = _generateCsvVuoto(pdfFileName);
          break;
        default:
          csvData = _generateCsvAutonomo(sections, pdfFileName);
      }

      final csvString = ListToCsvConverter().convert(csvData);

      // DEFENISCI csvFile QUI
      final csvFile = File(csvPath);  // <-- QUESTA RIGA MANCAVA
      await csvFile.writeAsString(csvString, flush: true);

      print('💾 CSV salvato in cache app: $csvPath');
      return csvFile;  // <-- ORA csvFile È DEFINITO
    } catch (e) {
      print('❌ Errore esportazione CSV: $e');
      return null;
    }
  }

// 2. Genera CSV per catalogo DB
  List<List<String>> _generateCsvFromCatalog(
      List<Map<String, dynamic>> sections,
      String pdfFileName
      ) {
    final csvData = <List<String>>[
      ['ID_CATALOGO', 'TITOLO', 'DESCRIZIONE', 'PAGINA', 'LIVELLO',
        'CATEGORIA', 'TAGS', 'DATA_INSERIMENTO', 'STATUS', 'NOTE']
    ];

    int idCounter = 1000;
    for (final item in sections) {
      csvData.add([
        (idCounter++).toString(),
        item['titolo']?.toString() ?? '',
        item['descrizione']?.toString() ?? '',
        item['pagina']?.toString() ?? '',
        item['livello']?.toString() ?? '',
        'PDF_SOMMARIO',
        'pdf,analisi,sommario',
        DateTime.now().toIso8601String(),
        'ATTIVO',
        'Generato automaticamente dal file: $pdfFileName'
      ]);
    }

    if (sections.isEmpty) {
      csvData.add([
        '1000', 'Esempio voce catalogo', 'Descrizione di esempio', '1', '1',
        'ESEMPIO', 'esempio,template', DateTime.now().toIso8601String(), 'ATTIVO', 'Voce di esempio'
      ]);
    }

    return csvData;
  }

// 3. Genera CSV autonomo
  List<List<String>> _generateCsvAutonomo(
      List<Map<String, dynamic>> sections,
      String pdfFileName
      ) {
    final csvData = <List<String>>[
      ['Titolo', 'Pagina', 'Livello', 'Tipo', 'File Fonte', 'Data Estrazione', 'Note']
    ];

    if (sections.isNotEmpty) {
      for (final item in sections) {
        csvData.add([
          item['titolo']?.toString() ?? '',
          item['pagina']?.toString() ?? '',
          item['livello']?.toString() ?? '',
          item['tipo']?.toString() ?? '',
          pdfFileName,
          DateTime.now().toIso8601String(),
          'Estratto automaticamente'
        ]);
      }
    } else {
      csvData.add([
        'Nessun dato estratto', '1', '1', 'nessuno',
        pdfFileName,
        DateTime.now().toIso8601String(),
        'Nessun brano trovato nel PDF'
      ]);
    }

    return csvData;
  }

// 4. Genera CSV vuoto (template)
  List<List<String>> _generateCsvVuoto(String pdfFileName) {
    return [
      ['SEZIONE', 'TITOLO', 'PAGINA_INIZIO', 'PAGINA_FINE', 'LIVELLO', 'DESCRIZIONE', 'NOTE'],
      ['1', 'Capitolo 1', '1', '10', '1', 'Inserire descrizione', ''],
      ['1.1', 'Sottocapitolo 1.1', '2', '5', '2', 'Inserire descrizione', ''],
      ['1.2', 'Sottocapitolo 1.2', '6', '10', '2', 'Inserire descrizione', ''],
      ['2', 'Capitolo 2', '11', '20', '1', 'Inserire descrizione', ''],
      ['', '', '', '', '', '', ''],
      ['NOTA:', 'Modificare questo template per inserire il sommario manualmente', '', '', '', '', ''],
      ['FILE_ORIGINE:', pdfFileName, '', '', '', '', ''],
      ['DATA_CREAZIONE:', DateTime.now().toIso8601String(), '', '', '', '', ''],
    ];
  }

// 5. Importa dati da CSV
  Future<List<Map<String, dynamic>>> importFromCsv(File csvFile) async {
    try {
      final csvString = await csvFile.readAsString();
      //final csvData = const CsvToListConverter().convert(csvString);
      final csvData = CsvToListConverter().convert(csvString);
      final sections = <Map<String, dynamic>>[];

      for (int i = 1; i < csvData.length; i++) {
        final row = csvData[i];
        if (row.length >= 3) {
          sections.add({
            'pagina': row[0].toString(),
            'pagDoc': row.length > 1 ? row[1].toString() : '',
            'titolo': row.length > 2 ? row[2].toString() : '',
            'autore': row.length > 3 ? row[3].toString() : '',
            'strumento': row.length > 4 ? row[4].toString() : '',
            'archivio': row.length > 5 ? row[5].toString() : '',
          });
        }
      }

      return sections;
    } catch (e) {
      print('Errore importazione CSV: $e');
      return [];
    }
  }

// 6. Estrai sezioni specifiche
  Future<List<Map<String, dynamic>>> exportSections({
    required List<Map<String, dynamic>> sections,
    required String pdfFileName,
    String? customName,
  }) async {
    try {
      final sectionsWithData = sections.where((section) =>
      (section['pagina']?.toString().isNotEmpty ?? false) ||
          (section['titolo']?.toString().isNotEmpty ?? false)
      ).toList();

      if (sectionsWithData.isEmpty) {
        return [];
      }

      final csvData = <List<String>>[
        ['Pagina', 'PagDoc', 'TitoloBrano', 'Autore', 'Strumento', 'Archivio', 'Volume', 'DataCreazione']
      ];

      for (final section in sectionsWithData) {
        csvData.add([
          section['pagina']?.toString() ?? '',
          section['pagDoc']?.toString() ?? '',
          section['titolo']?.toString() ?? '',
          section['autore']?.toString() ?? '',
          section['strumento']?.toString() ?? '',
          section['archivio']?.toString() ?? '',
          pdfFileName,
          DateTime.now().toIso8601String()
        ]);
      }

      final csvString = ListToCsvConverter().convert(csvData);
      final dir = await getTemporaryDirectory();  // <-- CAMBIA QUI
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final filename = customName ?? 'sections_export_$timestamp.csv';
      final csvPath = p.join(dir.path, filename);

      // DEFENISCI csvFile
      final csvFile = File(csvPath);  // <-- QUESTA RIGA MANCAVA
      await csvFile.writeAsString(csvString, flush: true);

      return sectionsWithData;
    } catch (e) {
      print('❌ Errore esportazione sezioni: $e');
      return [];
    }
  }

// 7. Utility per gestione file PDF
  String extractPdfFileName(String filePath) {
    return p.basename(filePath);
  }

  String cleanVolumeName(String fileName) {
    return fileName
        .replaceAll('.pdf', '')
        .replaceAll('.PDF', '')
        .trim();
  }

// 8. Ottieni metadati PDF
  Map<String, dynamic> getPdfMetadata(File pdfFile) {
    final file = File(pdfFile.path);
    final fileName = p.basename(file.path);
    final fileSizeKB = file.lengthSync() / 1024;

    return {
      'nome': fileName,
      'dimensione_kb': fileSizeKB.toStringAsFixed(1),
      'percorso': file.path,
      'data_modifica': file.lastModifiedSync(),
      'estensione': p.extension(file.path).toLowerCase(),
    };
  }
}
