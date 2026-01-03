// lib/services/pdf_catalog_service.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import '../pdf_extractor/pdf_extractor_service.dart';
import '../models/match_models.dart';

class PdfCatalogService {
  static final PdfCatalogService _instance = PdfCatalogService._internal();
  factory PdfCatalogService() => _instance;
  PdfCatalogService._internal();

  final PdfExtractorService _extractor = PdfExtractorService();

  // 🔥 METODO PRINCIPALE: Importa Catalogo da PDF
  Future<CatalogImportResult> importCatalogFromPdf(
      File pdfFile, {
        CatalogType catalogType = CatalogType.AUTODETECT,
        String? sport,
        String? season,
      }) async {
    debugPrint('📋 IMPORT CATALOGO DA PDF: ${pdfFile.path}');

    final stopwatch = Stopwatch()..start();

    try {
      // 1. Estrai dati dal PDF
      final extractionResult = await _extractor.extractFromPdf(
        pdfFile.path,
        config: ExtractionConfig(
          detectTables: true,
          generateCsv: true,
          tableDetection: TableDetectionConfig(
            minConfidence: 0.6,
            detectHeaders: true,
            knownHeaders: _getSportHeaders(sport),
          ),
        ),
      );

      // 2. Analizza e converti in oggetti Match/Catalog
      final catalog = await _parseToCatalog(
        extractionResult,
        catalogType: catalogType,
        sport: sport,
        season: season,
      );

      // 3. Genera CSV strutturato per LiveScore
      final csvFile = await _generateLiveScoreCsv(catalog, pdfFile);

      // 4. Salva nel database locale
      final savedItems = await _saveToLocalDatabase(catalog);

      return CatalogImportResult(
        success: true,
        pdfFile: pdfFile,
        csvFile: csvFile,
        catalog: catalog,
        itemsImported: savedItems,
        extractionStats: extractionResult.stats,
        importTime: stopwatch.elapsed,
      );

    } catch (e, stackTrace) {
      debugPrint('❌ ERRORE IMPORT CATALOGO: $e');
      debugPrint(stackTrace.toString());

      return CatalogImportResult(
        success: false,
        pdfFile: pdfFile,
        error: e.toString(),
        importTime: stopwatch.elapsed,
      );
    }
  }

  // 🔥 METODO: Importa Programma Partite da PDF
  Future<MatchScheduleImportResult> importMatchScheduleFromPdf(
      File pdfFile, {
        required String sport,
        required String league,
        required DateTime seasonStart,
      }) async {
    debugPrint('🏀 IMPORT PROGRAMMA PARTITE DA PDF');

    try {
      // Estrai tabelle con pattern di partite
      final tables = await _extractor.extractTablesWithPattern(
        pdfFile.path,
        _getMatchHeaders(),
        minColumns: 5,
      );

      if (tables.isEmpty) {
        return MatchScheduleImportResult(
          success: false,
          error: 'Nessuna tabella partite trovata nel PDF',
        );
      }

      // Converti tabelle in partite
      final List<Match> matches = [];

      for (final table in tables) {
        final tableMatches = _parseMatchesFromTable(
          table,
          sport: sport,
          league: league,
          seasonStart: seasonStart,
        );
        matches.addAll(tableMatches);
      }

      // Genera CSV per il programma
      final csvFile = await _generateMatchScheduleCsv(matches, pdfFile);

      return MatchScheduleImportResult(
        success: true,
        pdfFile: pdfFile,
        csvFile: csvFile,
        matches: matches,
        totalMatches: matches.length,
      );

    } catch (e) {
      debugPrint('❌ Errore import programma: $e');
      return MatchScheduleImportResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  // 🔥 METODO: Importa Risultati da PDF
  Future<ResultsImportResult> importResultsFromPdf(
      File pdfFile, {
        required String sport,
        required String competition,
        required DateTime matchDate,
      }) async {
    debugPrint('📊 IMPORT RISULTATI DA PDF');

    try {
      final result = await _extractor.extractFromPdf(pdfFile.path);

      // Cerca risultati nelle tabelle
      final List<MatchResult> matchResults = [];

      for (final table in result.allTables) {
        final results = _parseResultsFromTable(
          table,
          sport: sport,
          competition: competition,
          matchDate: matchDate,
        );
        matchResults.addAll(results);
      }

      // Cerca risultati nel testo (per PDF non tabellari)
      final textResults = _parseResultsFromText(
        result.allText,
        sport: sport,
        competition: competition,
        matchDate: matchDate,
      );
      matchResults.addAll(textResults);

      return ResultsImportResult(
        success: true,
        pdfFile: pdfFile,
        results: matchResults,
        totalResults: matchResults.length,
      );

    } catch (e) {
      return ResultsImportResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  // 🔥 METODO: Importa Classifiche da PDF
  Future<StandingsImportResult> importStandingsFromPdf(
      File pdfFile, {
        required String sport,
        required String league,
        required int seasonYear,
      }) async {
    debugPrint('📈 IMPORT CLASSIFICHE DA PDF');

    try {
      final tables = await _extractor.extractTablesWithPattern(
        pdfFile.path,
        _getStandingsHeaders(),
        minColumns: 8,
      );

      final List<TeamStanding> standings = [];

      for (final table in tables) {
        final tableStandings = _parseStandingsFromTable(table);
        standings.addAll(tableStandings);
      }

      return StandingsImportResult(
        success: true,
        pdfFile: pdfFile,
        standings: standings,
        league: league,
        seasonYear: seasonYear,
      );

    } catch (e) {
      return StandingsImportResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  // 🔥 METODO: Importa Statistiche Giocatori da PDF
  Future<PlayerStatsImportResult> importPlayerStatsFromPdf(
      File pdfFile, {
        required String sport,
        required String team,
        required String season,
      }) async {
    debugPrint('🎯 IMPORT STATISTICHE GIOCATORI DA PDF');

    try {
      final result = await _extractor.extractFromPdf(pdfFile.path);

      final List<PlayerStatistics> playerStats = [];

      for (final table in result.allTables) {
        if (_isPlayerStatsTable(table)) {
          final stats = _parsePlayerStatsFromTable(table);
          playerStats.addAll(stats);
        }
      }

      return PlayerStatsImportResult(
        success: true,
        pdfFile: pdfFile,
        playerStats: playerStats,
        team: team,
        season: season,
      );

    } catch (e) {
      return PlayerStatsImportResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  // 🔥 METODO: Batch Import multipli PDF
  Future<BatchImportResult> batchImportFromPdfs(
      List<File> pdfFiles, {
        required ImportType importType,
        Map<String, dynamic>? metadata,
      }) async {
    debugPrint('📚 BATCH IMPORT DA ${pdfFiles.length} PDF');

    final results = await Future.wait(
      pdfFiles.map((file) => _importSingleFile(file, importType, metadata)),
    );

    final successful = results.where((r) => r.success).length;

    return BatchImportResult(
      totalFiles: pdfFiles.length,
      successfulImports: successful,
      failedImports: pdfFiles.length - successful,
      results: results,
      importType: importType,
    );
  }

  // ============ METODI PRIVATI ============

  Future<File> _generateLiveScoreCsv(SportCatalog catalog, File pdfFile) async {
    final csvData = <List<dynamic>>[];

    // Intestazioni
    csvData.add([
      'ID', 'Sport', 'Categoria', 'Nome', 'Descrizione',
      'Data', 'Ora', 'Luogo', 'Squadra Casa', 'Squadra Ospite',
      'Previsione', 'Importanza', 'Stato', 'Fonte PDF'
    ]);

    // Dati
    for (final item in catalog.items) {
      csvData.add([
        item.id,
        catalog.sport,
        item.category,
        item.name,
        item.description,
        item.date?.toIso8601String(),
        item.time,
        item.venue,
        item.homeTeam,
        item.awayTeam,
        item.prediction,
        item.importance,
        item.status,
        pdfFile.path,
      ]);
    }

    final csvString = const ListToCsvConverter().convert(csvData);
    final dir = await getApplicationDocumentsDirectory();
    final csvPath = '${dir.path}/livescore_import_${DateTime.now().millisecondsSinceEpoch}.csv';

    return File(csvPath).writeAsString(csvString);
  }

  List<String> _getSportHeaders(String? sport) {
    final headers = {
      'calcio': ['squadra', 'risultato', 'gol', 'partita', 'campo'],
      'basket': ['punti', 'rimbalzi', 'assist', 'quarter', 'canestro'],
      'tennis': ['set', 'game', 'break', 'ace', 'doppio fallo'],
      'rugby': ['meta', 'trasformazione', 'drop', 'punizione', 'mischia'],
      'formula1': ['giri', 'tempo', 'pole', 'pit stop', 'griglia'],
    };

    return headers[sport?.toLowerCase()] ??
        ['data', 'ora', 'squadra', 'risultato', 'partita'];
  }

  List<String> _getMatchHeaders() {
    return [
      'data', 'ora', 'incontro', 'partita', 'match',
      'squadra', 'team', 'home', 'away', 'vs',
      'giornata', 'round', 'turno', 'phase'
    ];
  }

  List<String> _getStandingsHeaders() {
    return [
      'pos', 'posizione', 'squadra', 'pg', 'pv', 'pn', 'pp',
      'gf', 'gs', 'dg', 'punti', 'vittorie', 'pareggi', 'sconfitte'
    ];
  }

  Future<ImportResult> _importSingleFile(
      File file,
      ImportType importType,
      Map<String, dynamic>? metadata,
      ) async {
    try {
      switch (importType) {
        case ImportType.MATCH_SCHEDULE:
          return await importMatchScheduleFromPdf(
            file,
            sport: metadata?['sport'] ?? 'calcio',
            league: metadata?['league'] ?? '',
            seasonStart: metadata?['seasonStart'] ?? DateTime.now(),
          );

        case ImportType.RESULTS:
          return await importResultsFromPdf(
            file,
            sport: metadata?['sport'] ?? 'calcio',
            competition: metadata?['competition'] ?? '',
            matchDate: metadata?['matchDate'] ?? DateTime.now(),
          );

        case ImportType.STANDINGS:
          return await importStandingsFromPdf(
            file,
            sport: metadata?['sport'] ?? 'calcio',
            league: metadata?['league'] ?? '',
            seasonYear: metadata?['seasonYear'] ?? DateTime.now().year,
          );

        case ImportType.PLAYER_STATS:
          return await importPlayerStatsFromPdf(
            file,
            sport: metadata?['sport'] ?? 'calcio',
            team: metadata?['team'] ?? '',
            season: metadata?['season'] ?? '',
          );

        default:
          return await importCatalogFromPdf(
            file,
            catalogType: CatalogType.AUTODETECT,
            sport: metadata?['sport'],
            season: metadata?['season'],
          );
      }
    } catch (e) {
      return ImportResult(
        success: false,
        error: e.toString(),
        file: file,
      );
    }
  }
}

// ============ MODELLI PER LIVE SCORE ============

class SportCatalog {
  final String sport;
  final String? league;
  final String? season;
  final List<CatalogItem> items;
  final DateTime importDate;

  SportCatalog({
    required this.sport,
    this.league,
    this.season,
    required this.items,
    required this.importDate,
  });
}

class CatalogItem {
  final String id;
  final String name;
  final String category;
  final String? description;
  final DateTime? date;
  final String? time;
  final String? venue;
  final String? homeTeam;
  final String? awayTeam;
  final String? prediction;
  final int importance;
  final String status;

  CatalogItem({
    required this.id,
    required this.name,
    required this.category,
    this.description,
    this.date,
    this.time,
    this.venue,
    this.homeTeam,
    this.awayTeam,
    this.prediction,
    this.importance = 1,
    this.status = 'scheduled',
  });
}

enum CatalogType {
  AUTODETECT,
  MATCH_SCHEDULE,
  PLAYER_STATS,
  STANDINGS,
  RESULTS,
  TEAM_INFO
}

enum ImportType {
  CATALOG,
  MATCH_SCHEDULE,
  RESULTS,
  STANDINGS,
  PLAYER_STATS,
  ALL
}

// ============ RISULTATI IMPORT ============

class CatalogImportResult extends ImportResult {
  final SportCatalog? catalog;
  final List<CatalogItem>? itemsImported;
  final ExtractionStats? extractionStats;

  CatalogImportResult({
    required super.success,
    super.pdfFile,
    super.csvFile,
    super.error,
    super.importTime,
    this.catalog,
    this.itemsImported,
    this.extractionStats,
  });
}

class MatchScheduleImportResult extends ImportResult {
  final List<Match>? matches;
  final int? totalMatches;

  MatchScheduleImportResult({
    required super.success,
    super.pdfFile,
    super.csvFile,
    super.error,
    this.matches,
    this.totalMatches,
  });
}

class ResultsImportResult extends ImportResult {
  final List<MatchResult>? results;
  final int? totalResults;

  ResultsImportResult({
    required super.success,
    super.pdfFile,
    super.error,
    this.results,
    this.totalResults,
  });
}

class StandingsImportResult extends ImportResult {
  final List<TeamStanding>? standings;
  final String? league;
  final int? seasonYear;

  StandingsImportResult({
    required super.success,
    super.pdfFile,
    super.error,
    this.standings,
    this.league,
    this.seasonYear,
  });
}

class PlayerStatsImportResult extends ImportResult {
  final List<PlayerStatistics>? playerStats;
  final String? team;
  final String? season;

  PlayerStatsImportResult({
    required super.success,
    super.pdfFile,
    super.error,
    this.playerStats,
    this.team,
    this.season,
  });
}

class BatchImportResult {
  final int totalFiles;
  final int successfulImports;
  final int failedImports;
  final List<ImportResult> results;
  final ImportType importType;
  final DateTime importDate;

  BatchImportResult({
    required this.totalFiles,
    required this.successfulImports,
    required this.failedImports,
    required this.results,
    required this.importType,
  }) : importDate = DateTime.now();
}

abstract class ImportResult {
  final bool success;
  final File? pdfFile;
  final File? csvFile;
  final String? error;
  final Duration? importTime;

  ImportResult({
    required this.success,
    this.pdfFile,
    this.csvFile,
    this.error,
    this.importTime,
  });
}