// lib/services/database_service.dart - VERSIONE COMPLETA CON IMPORT AVANZATO
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseService with ChangeNotifier {
  static DatabaseService? _instance;
  Database? _dbGlobale;
  Database? _dbCatalogoAttivo;

  static const String _dbGlobaleName = 'DBGlobale.db';
  static const String _vecchioDbName = 'VecchioDb.db';

  String _percorsoPdf = '';
  String _databasePath = '';
  String _activeCatalogDbName = '';

  factory DatabaseService() => _instance ??= DatabaseService._internal();
  DatabaseService._internal();

  Database? get dbGlobale => _dbGlobale;
  Database? get dbCatalogoAttivo => _dbCatalogoAttivo;
  String get percorsoPdf => _percorsoPdf;
  String get databasePath => _databasePath;
  String get activeCatalogDbName => _activeCatalogDbName;

  Future<void> initialize() async {
    final supportDir = await getApplicationSupportDirectory();
    _databasePath = supportDir.path;
    await Directory(_databasePath).create(recursive: true);
    final path = p.join(_databasePath, _dbGlobaleName);

    _dbGlobale = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await _creaSchemaDbGlobale(db);
        await _popolaDatiGlobaliDefault(db);
      },
      onOpen: (db) async {
        await _verificaMigrazioneSchema(db);
      },
    );

    await synchronizeCatalogs();
    await _loadConfigFromDb();

    await runDiagnostics();
  }

  Future<void> reloadConfig() async {
    await _loadConfigFromDb();
    notifyListeners();
  }

  Future<void> _creaSchemaDbGlobale(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS DatiSistremaApp (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        SistemaOperativo TEXT,
        PercorsoPdf TEXT,
        Percorsodatabase TEXT,
        id_catalogo_attivo INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS elenco_cataloghi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome_catalogo TEXT NOT NULL UNIQUE,
        nome_file_db TEXT NOT NULL UNIQUE,
        FilesPath TEXT,
        AppPath TEXT,
        descrizione TEXT,
        data_creazione TEXT DEFAULT (STRFTIME('%Y-%m-%d %H:%M:%S', 'NOW', 'localtime')),
        data_ultimo_aggiornamento TEXT,
        conteggio_brani INTEGER DEFAULT 0,
        icona_catalogo TEXT
      )
    ''');
  }

  Future<void> _popolaDatiGlobaliDefault(Database db) async {
    final ora = DateTime.now().toIso8601String();

    String defaultPath = Platform.isAndroid
        ? '/storage/emulated/0/'
        : r'C:\';

    await db.insert('DatiSistremaApp', {
      'SistemaOperativo': Platform.isAndroid ? 'Android' : 'Windows',
      'PercorsoPdf': defaultPath,
      'Percorsodatabase': _databasePath,
      'id_catalogo_attivo': 1
    });

    await db.insert('elenco_cataloghi', {
      'nome_catalogo': 'Catalogo Principale',
      'nome_file_db': _vecchioDbName,
      'FilesPath': defaultPath,
      'AppPath': _databasePath,
      'descrizione': 'Database iniziale',
      'data_creazione': ora,
      'data_ultimo_aggiornamento': ora,
      'conteggio_brani': 0,
      'icona_catalogo': 'default'
    });
  }

  Future<void> _verificaMigrazioneSchema(Database db) async {
    try {
      final resDati = await db.rawQuery("PRAGMA table_info('DatiSistremaApp')");
      final colDati = resDati.map((e) => e['name'] as String).toList();
      if (!colDati.contains('PercorsoPdf')) await db.execute('ALTER TABLE DatiSistremaApp ADD COLUMN PercorsoPdf TEXT');
      if (!colDati.contains('id_catalogo_attivo')) await db.execute('ALTER TABLE DatiSistremaApp ADD COLUMN id_catalogo_attivo INTEGER DEFAULT 1');

      final resCat = await db.rawQuery("PRAGMA table_info('elenco_cataloghi')");
      final colCat = resCat.map((e) => e['name'] as String).toList();

      if (!colCat.contains('nome_file_db')) await db.execute('ALTER TABLE elenco_cataloghi ADD COLUMN nome_file_db TEXT NOT NULL UNIQUE');
      if (!colCat.contains('FilesPath')) await db.execute('ALTER TABLE elenco_cataloghi ADD COLUMN FilesPath TEXT');
      if (!colCat.contains('AppPath')) await db.execute('ALTER TABLE elenco_cataloghi ADD COLUMN AppPath TEXT');
      if (!colCat.contains('descrizione')) await db.execute('ALTER TABLE elenco_cataloghi ADD COLUMN descrizione TEXT');
      if (!colCat.contains('data_creazione')) await db.execute('ALTER TABLE elenco_cataloghi ADD COLUMN data_creazione TEXT');
      if (!colCat.contains('data_ultimo_aggiornamento')) await db.execute('ALTER TABLE elenco_cataloghi ADD COLUMN data_ultimo_aggiornamento TEXT');
      if (!colCat.contains('conteggio_brani')) await db.execute('ALTER TABLE elenco_cataloghi ADD COLUMN conteggio_brani INTEGER DEFAULT 0');
      if (!colCat.contains('icona_catalogo')) await db.execute('ALTER TABLE elenco_cataloghi ADD COLUMN icona_catalogo TEXT');

      if (colCat.contains('nome_catalogo')) {
        try {
          await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_nome_catalogo_unique ON elenco_cataloghi(nome_catalogo)');
          await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_nome_file_db_unique ON elenco_cataloghi(nome_file_db)');
        } catch (_) {}
      }

    } catch (e) {
      debugPrint('âš ï¸ Errore migrazione: $e');
    }
  }

  Future<void> _loadConfigFromDb() async {
    if (_dbGlobale == null) return;
    try {
      final config = await _dbGlobale!.query('DatiSistremaApp', limit: 1);

      String fallbackPath = Platform.isAndroid
          ? '/storage/emulated/0/'
          : r'C:\';

      if (config.isNotEmpty) {
        _percorsoPdf = config.first['PercorsoPdf'] as String? ?? fallbackPath;
      } else {
        _percorsoPdf = fallbackPath;
      }

      final catalogoAttivo = await getCurrentVolume();
      if (catalogoAttivo.isNotEmpty) {
        _activeCatalogDbName = catalogoAttivo['nome_file_db'] as String? ?? _vecchioDbName;
        await _caricaCatalogoAttivo();
      }
    } catch (e) {
      debugPrint('Errore caricamento configurazione: $e');
    }
  }

  Future<void> _caricaCatalogoAttivo() async {
    try {
      if (_dbCatalogoAttivo != null) {
        await _dbCatalogoAttivo!.close();
        _dbCatalogoAttivo = null;
      }

      if (_activeCatalogDbName.isNotEmpty) {
        final dbPath = p.join(_databasePath, _activeCatalogDbName);
        debugPrint('ðŸ“‚ Tentativo di aprire database: $dbPath');

        _dbCatalogoAttivo = await openDatabase(dbPath);
        debugPrint('ðŸŽ¯ Catalogo attivo caricato: $_activeCatalogDbName');

        await _diagnosticaImmediataDatabase();
      }
    } catch (e) {
      debugPrint('âŒ Errore caricamento catalogo: $e');
    }
  }

  Future<void> _diagnosticaImmediataDatabase() async {
    if (_dbCatalogoAttivo == null) return;

    try {
      debugPrint('\nðŸ” DIAGNOSTICA IMMEDIATA DATABASE');
      debugPrint('==================================');

      final tables = await _dbCatalogoAttivo!.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name"
      );

      debugPrint('ðŸ“‹ Tabelle nel database:');
      for (final table in tables) {
        debugPrint('   - ${table['name']}');
      }

      final countSpartiti = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti');
      final countFTS = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti_fts');

      final numSpartiti = countSpartiti.first['count'] as int? ?? 0;
      final numFTS = countFTS.first['count'] as int? ?? 0;

      debugPrint('ðŸ“Š Conteggio record:');
      debugPrint('   - spartiti: $numSpartiti');
      debugPrint('   - spartiti_fts: $numFTS');

      if (numSpartiti > 0) {
        final primaRiga = await _dbCatalogoAttivo!.rawQuery('SELECT * FROM spartiti LIMIT 1');
        if (primaRiga.isNotEmpty) {
          debugPrint('ðŸ“„ Struttura prima riga spartiti:');
          primaRiga.first.forEach((key, value) {
            debugPrint('   - $key: $value (${value.runtimeType})');
          });
        }
      }

      debugPrint('\nðŸ§ª TEST RICERCA BASE:');
      final testResults = await _dbCatalogoAttivo!.rawQuery('''
        SELECT titolo, autore FROM spartiti 
        WHERE titolo LIKE '%test%' OR autore LIKE '%test%' 
        LIMIT 5
      ''');

      debugPrint('   Risultati ricerca "test": ${testResults.length}');
      if (testResults.isNotEmpty) {
        for (int i = 0; i < testResults.length; i++) {
          debugPrint('   ${i + 1}. ${testResults[i]['titolo']} - ${testResults[i]['autore']}');
        }
      }

      debugPrint('\nðŸ§ª TEST RICERCA FTS:');
      try {
        final testFTS = await _dbCatalogoAttivo!.rawQuery('''
          SELECT s.titolo, s.autore 
          FROM spartiti s
          JOIN spartiti_fts f ON s.IdBra = f.rowid
          WHERE spartiti_fts MATCH 'test'
          LIMIT 5
        ''');

        debugPrint('   Risultati FTS "test": ${testFTS.length}');
        if (testFTS.isNotEmpty) {
          for (int i = 0; i < testFTS.length; i++) {
            debugPrint('   ${i + 1}. ${testFTS[i]['titolo']} - ${testFTS[i]['autore']}');
          }
        } else {
          debugPrint('   âš ï¸ Nessun risultato FTS');
        }
      } catch (e) {
        debugPrint('   âŒ Errore ricerca FTS: $e');
      }

      debugPrint('âœ… Diagnostica completata\n');

    } catch (e) {
      debugPrint('âŒ Errore diagnostica database: $e');
    }
  }

  Future<Map<String, dynamic>> getCurrentVolume() async {
    if (_dbGlobale == null) return {};
    try {
      final res = await _dbGlobale!.query('DatiSistremaApp', limit: 1);
      if (res.isNotEmpty) {
        final id = res.first['id_catalogo_attivo'] as int? ?? 1;
        final cat = await _dbGlobale!.query('elenco_cataloghi', where: 'id = ?', whereArgs: [id]);
        return cat.isNotEmpty ? cat.first : {};
      }
    } catch (_) {}
    return {};
  }

  Future<List<Map<String, dynamic>>> getAvailableVolumes() async {
    if (_dbGlobale == null) return [];
    return await _dbGlobale!.query('elenco_cataloghi', orderBy: 'nome_catalogo');
  }

  Future<bool> switchVolume(String dbName) async {
    try {
      final res = await _dbGlobale!.query('elenco_cataloghi',
          where: 'nome_file_db = ?',
          whereArgs: [dbName],
          limit: 1
      );

      if (res.isNotEmpty) {
        await _dbGlobale!.update('DatiSistremaApp',
            {'id_catalogo_attivo': res.first['id']},
            where: 'id = 1'
        );
        _activeCatalogDbName = dbName;
        await _caricaCatalogoAttivo();
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> synchronizeCatalogs() async {
    if (_dbGlobale == null) return;

    debugPrint('ðŸ”„ Sincronizzazione cataloghi...');

    try {
      final cataloghi = await _dbGlobale!.query('elenco_cataloghi');
      debugPrint('ðŸ“‹ Cataloghi nel DB globale: ${cataloghi.length}');

      for (final catalogo in cataloghi) {
        final dbName = catalogo['nome_file_db'] as String?;
        final nomeCatalogo = catalogo['nome_catalogo'] as String? ?? 'Sconosciuto';

        if (dbName != null && dbName.isNotEmpty) {
          final dbPath = p.join(_databasePath, dbName);

          if (!await File(dbPath).exists()) {
            debugPrint('ðŸ“ Database non trovato: $nomeCatalogo ($dbName)');

            if (dbName == _vecchioDbName) {
              await _creaSchemaECopiaDatiConTrigger(dbName);
            } else {
              await createCatalogoDatabase(dbName);
            }
          } else {
            debugPrint('âœ… Database esiste: $nomeCatalogo');
          }
        }
      }

      debugPrint('âœ… Sincronizzazione cataloghi completata');

    } catch (e) {
      debugPrint('âŒ Errore sincronizzazione cataloghi: $e');
    }
  }
  /// Ottimizza il database (compatta, ricostruisce indici, VACUUM)
  Future<Map<String, dynamic>> ottimizzaDatabase() async {
    final stopwatch = Stopwatch()..start();

    try {
      debugPrint('\n⚙️ OTTIMIZZAZIONE DATABASE IN CORSO...');
      debugPrint('==================================');

      if (_dbCatalogoAttivo == null) {
        throw Exception('Nessun database attivo');
      }

      // 1. Esegui VACUUM per compattare il database
      debugPrint('1. Compattazione database (VACUUM)...');
      await _dbCatalogoAttivo!.execute('VACUUM');

      // 2. Ricostruisci indici
      debugPrint('2. Ricostruzione indici (REINDEX)...');
      await _dbCatalogoAttivo!.execute('REINDEX');

      // 3. Aggiorna statistiche query planner
      debugPrint('3. Aggiornamento statistiche (ANALYZE)...');
      await _dbCatalogoAttivo!.execute('ANALYZE');

      // 4. Verifica e sincronizza FTS se necessario
      debugPrint('4. Verifica stato FTS...');
      final ftsStatus = await getFTSStatus();
      if (ftsStatus['needs_reindex'] == true) {
        debugPrint('   FTS non sincronizzato, avvio reindicizzazione...');
        await risincronizzaFTSCompleta();
      } else {
        debugPrint('   ✅ FTS già sincronizzato');
      }

      // 5. Sincronizza conteggi cataloghi
      debugPrint('5. Sincronizzazione conteggi...');
      await syncAllCatalogCounts();

      final duration = stopwatch.elapsedMilliseconds;

      debugPrint('\n✅ OTTIMIZZAZIONE COMPLETATA');
      debugPrint('   Tempo: ${duration}ms');
      debugPrint('   Database: $_activeCatalogDbName');

      return {
        'success': true,
        'duration_ms': duration,
        'database': _activeCatalogDbName,
        'message': 'Database ottimizzato con successo'
      };

    } catch (e) {
      debugPrint('❌ Errore ottimizzazione database: $e');
      return {
        'success': false,
        'error': e.toString(),
        'message': 'Errore durante l\'ottimizzazione'
      };
    }
  }

  /// Pulisce completamente il database attivo (ELIMINA TUTTI I RECORD - PERICOLOSO!)
  Future<Map<String, dynamic>> pulisciDatabaseCompleto() async {
    try {
      debugPrint('\n⚠️⚠️⚠️ PULIZIA COMPLETA DATABASE - OPERAZIONE PERICOLOSA!');
      debugPrint('======================================================');

      if (_activeCatalogDbName.isEmpty) {
        throw Exception('Nessun catalogo attivo');
      }

      if (_dbCatalogoAttivo == null) {
        throw Exception('Database non accessibile');
      }

      // Conta record prima della pulizia
      final countBefore = await _dbCatalogoAttivo!.rawQuery(
          'SELECT COUNT(*) as count FROM spartiti'
      );
      final recordsBefore = countBefore.first['count'] as int? ?? 0;

      debugPrint('📊 STATO PRE-PULIZIA:');
      debugPrint('   - Database: $_activeCatalogDbName');
      debugPrint('   - Record totali: $recordsBefore');

      if (recordsBefore == 0) {
        debugPrint('ℹ️ Database già vuoto, nessuna operazione necessaria');
        return {
          'success': true,
          'records_eliminati': 0,
          'message': 'Database già vuoto'
        };
      }

      // Disabilita trigger temporaneamente
      debugPrint('🔧 Disabilitazione trigger FTS...');
      await _dbCatalogoAttivo!.execute('DROP TRIGGER IF EXISTS spartiti_ai');
      await _dbCatalogoAttivo!.execute('DROP TRIGGER IF EXISTS spartiti_au');
      await _dbCatalogoAttivo!.execute('DROP TRIGGER IF EXISTS spartiti_ad');

      // Elimina TUTTI i dati (prima FTS, poi spartiti)
      debugPrint('🗑️ Eliminazione record...');
      await _dbCatalogoAttivo!.transaction((txn) async {
        await txn.delete('spartiti_fts');
        await txn.delete('spartiti');
      });

      // Ricrea trigger
      debugPrint('🔧 Ricreazione trigger FTS...');
      await _creaTriggerFTS(_dbCatalogoAttivo!);

      // Aggiorna conteggio nel catalogo globale
      await _updateCatalogCount(_activeCatalogDbName, 0);

      // Verifica che sia vuoto
      final countAfter = await _dbCatalogoAttivo!.rawQuery(
          'SELECT COUNT(*) as count FROM spartiti'
      );
      final recordsAfter = countAfter.first['count'] as int? ?? 0;

      debugPrint('\n✅ PULIZIA COMPLETATA');
      debugPrint('   - Record eliminati: $recordsBefore');
      debugPrint('   - Record rimanenti: $recordsAfter');
      debugPrint('   - Database: $_activeCatalogDbName');

      notifyListeners();

      return {
        'success': true,
        'records_eliminati': recordsBefore,
        'records_rimanenti': recordsAfter,
        'database': _activeCatalogDbName,
        'message': 'Database pulito completamente'
      };

    } catch (e) {
      debugPrint('❌ Errore durante la pulizia del database: $e');

      // Tentativo di ripristinare i trigger in caso di errore
      try {
        if (_dbCatalogoAttivo != null) {
          await _creaTriggerFTS(_dbCatalogoAttivo!);
        }
      } catch (e2) {
        debugPrint('⚠️ Errore nel ripristino trigger: $e2');
      }

      rethrow;
    }
  }
  Future<List<Map<String, dynamic>>> getTempCsvFiles() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final files = await tempDir.list().toList();

      List<Map<String, dynamic>> csvFiles = [];

      for (final entity in files) {
        if (entity is File) {
          final path = entity.path;
          final fileName = p.basename(path);

          if (fileName.toLowerCase().endsWith('.csv') ||
              fileName.toLowerCase().endsWith('.txt')) {

            final stat = entity.statSync();
            final size = stat.size;
            final modified = stat.modified;

            csvFiles.add({
              'path': path,
              'name': fileName,
              'size': size,
              'modified': modified,
              'sizeFormatted': _formatFileSize(size),
              'dateFormatted': '${modified.day}/${modified.month}/${modified.year} ${modified.hour}:${modified.minute}',
            });
          }
        }
      }

      csvFiles.sort((a, b) => b['modified'].compareTo(a['modified']));

      return csvFiles;
    } catch (e) {
      debugPrint('âŒ Errore lettura file temporanei: $e');
      return [];
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1048576) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }

  Future<void> _creaSchemaECopiaDatiConTrigger(String dbName) async {
    final dbPath = p.join(_databasePath, dbName);

    try {
      debugPrint('\nðŸš€ CREAZIONE DATABASE CON TRIGGER ATTIVI');
      debugPrint('=========================================');

      debugPrint('1ï¸âƒ£  Creazione schema con trigger FTS...');
      await createCatalogoDatabase(dbName);

      final db = await openDatabase(dbPath);

      debugPrint('2ï¸âƒ£  Copia dati con indicizzazione automatica...');
      await _copiaDatiDaAssetConIndicizzazioneAutomatica(db, dbName);

      await db.close();

      debugPrint('âœ… Database creato con successo');

    } catch (e) {
      debugPrint('âŒ Errore creazione database: $e');
      await createCatalogoDatabase(dbName);
    }
  }

  Future<void> _copiaDatiDaAssetConIndicizzazioneAutomatica(Database db, String dbName) async {
    int copiedCount = 0;
    try {
      debugPrint('📥 Caricamento asset per import UNIFICATO...');

      final ByteData data = await rootBundle.load('assets/databases/$dbName');
      final tempDir = await getTemporaryDirectory();
      final tempPath = p.join(tempDir.path, 'temp_unified_$dbName');
      await File(tempPath).writeAsBytes(data.buffer.asUint8List());

      final tempDb = await openDatabase(tempPath, readOnly: true);

      // ✅ SOLO dalla tabella spartiti dell'asset
      final spartiti = await tempDb.rawQuery('SELECT * FROM spartiti');
      final total = spartiti.length;

      debugPrint('📊 Record da importare (solo da spartiti): $total');

      if (total == 0) {
        debugPrint('ℹ️ Asset vuoto');
        await tempDb.close();
        await File(tempPath).delete();
        return;
      }

      debugPrint('\n🔧 CONFIGURAZIONE SISTEMA OPERATIVO:');
      debugPrint('   - Platform.isAndroid: ${Platform.isAndroid}');
      debugPrint('   - Platform.isWindows: ${Platform.isWindows}');
      debugPrint('   - Platform.isLinux: ${Platform.isLinux}');
      debugPrint('   - Platform.isMacOS: ${Platform.isMacOS}');
      debugPrint('   - Platform.isIOS: ${Platform.isIOS}');

      // ✅ STAMPA IL COMANDO SQL DETTAGLIATO
      _stampaComandoSQLDebug();

      debugPrint('\n🔄 Importazione con percorsi calcolati dinamicamente...');

      const batchSize = 1000;

      for (int i = 0; i < total; i += batchSize) {
        final end = (i + batchSize) < total ? (i + batchSize) : total;

        await db.transaction((txn) async {
          for (int j = i; j < end; j++) {
            final spartito = Map<String, dynamic>.from(spartiti[j]);

            try {
              // ✅ CALCOLA PERCORSI DINAMICAMENTE
              final recordModificato = _calcolaEPreparaRecord(spartito);

              // ✅ STAMPA PRIMO RECORD PER DEBUG
              if (copiedCount == 0) {
                _stampaRecordDebug(spartito, recordModificato);
              }

              await txn.insert('spartiti', recordModificato);
              copiedCount++;
            } catch (e) {
              debugPrint('⚠️ Errore record $j: $e');
            }
          }
        });

        if (copiedCount % 5000 == 0) {
          debugPrint('   📦 Importati $copiedCount/$total record');
        }
      }

      await tempDb.close();
      await File(tempPath).delete();

      debugPrint('\n✅ Importazione unificata completata: $copiedCount record');

    } catch (e) {
      debugPrint('❌ Errore importazione unificata: $e');
      rethrow;
    }
  }

// ✅ FUNZIONE PER STAMPARE IL COMANDO SQL
  void _stampaComandoSQLDebug() {
    final isWindows = Platform.isWindows;
    final isAndroid = Platform.isAndroid;

    debugPrint('\n📝 COMANDO SQL DI INSERIMENTO (CONCATENATO):');
    debugPrint('==============================================');

    debugPrint('''
INSERT INTO spartiti (
  IdBra, titolo, autore, strumento, volume, 
  PercRadice, PercResto, PrimoLink,
  TipoMulti, TipoDocu, ArchivioProvenienza, 
  NumPag, NumOrig, IdVolume, IdAutore
)
SELECT 
  IdBra,
  titolo,
  autore,
  strumento,
  volume,
  -- PercRadice calcolata dinamicamente
  ${isWindows ? "PercRadice" : isAndroid ? "'/storage/emulated/0/'" : "'/'"} as PercRadice,
  -- PercResto calcolato dinamicamente
  ${isWindows ? "PercResto" : "REPLACE(PercResto, '\\\\', '/')"} as PercResto,
  -- PrimoLink calcolato dinamicamente
  ${isWindows ? "PrimoLink" :
    isAndroid ? "'/storage/emulated/0/' || REPLACE(PercResto, '\\\\', '/') || volume" :
    "'/' || REPLACE(PercResto, '\\\\', '/') || volume"} as PrimoLink,
  TipoMulti,
  TipoDocu,
  ArchivioProvenienza,
  NumPag,
  NumOrig,
  IdVolume,
  IdAutore
FROM spartiti
''');

    debugPrint('\n🔍 LOGICA APPLICATA:');
    debugPrint('   - Sistema Operativo: ${_getOSName()}');
    debugPrint('   - PercRadice: ${isWindows ? 'Mantiene valore dall\'asset' : isAndroid ? '\'/storage/emulated/0/\'' : '\'/\''}');
    debugPrint('   - PercResto: ${isWindows ? 'Mantiene barre \'\\\'' : 'Converte barre in \'/\''}');
    debugPrint('   - PrimoLink: ${isWindows ? 'Mantiene valore dall\'asset' : 'Costruito dinamicamente: PercRadice + PercResto + volume'}');
  }

// ✅ FUNZIONE PER STAMPARE DETTAGLIO DEL PRIMO RECORD
  void _stampaRecordDebug(Map<String, dynamic> originale, Map<String, dynamic> modificato) {
    debugPrint('\n📊 PRIMO RECORD - TRASFORMAZIONE:');
    debugPrint('=================================');
    debugPrint('📥 VALORI ORIGINALI (dall\'asset):');
    debugPrint('   - IdBra: ${originale['IdBra']}');
    debugPrint('   - titolo: ${originale['titolo']}');
    debugPrint('   - volume: ${originale['volume']}');
    debugPrint('   - PercRadice: "${originale['PercRadice']}"');
    debugPrint('   - PercResto: "${originale['PercResto']}"');
    debugPrint('   - PrimoLink: "${originale['PrimoLink']}"');

    debugPrint('\n📤 VALORI CALCOLATI (per ${_getOSName()}):');
    debugPrint('   - PercRadice: "${modificato['PercRadice']}"');
    debugPrint('   - PercResto: "${modificato['PercResto']}"');
    debugPrint('   - PrimoLink: "${modificato['PrimoLink']}"');

    // Verifica trasformazioni
    if (!Platform.isWindows && originale.containsKey('PercResto')) {
      final originalPercResto = originale['PercResto']?.toString() ?? '';
      final modifiedPercResto = modificato['PercResto']?.toString() ?? '';

      if (originalPercResto.contains(r'\') && !modifiedPercResto.contains(r'\')) {
        debugPrint('   ✅ Trasformazione barre: \\ → /');
      }
    }
  }

// ✅ FUNZIONE PER NOME SO
  String _getOSName() {
    if (Platform.isAndroid) return 'Android';
    if (Platform.isIOS) return 'iOS';
    if (Platform.isWindows) return 'Windows';
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isLinux) return 'Linux';
    return 'Sconosciuto';
  }

// ✅ MODIFICA ANCHE LA VERSIONE SQL PURA CON DEBUG
  Future<void> _importaConSQLDirettoConDebug(Database db, String tempPath) async {
    final tempDb = await openDatabase(tempPath, readOnly: true);

    final isWindows = Platform.isWindows;
    final isAndroid = Platform.isAndroid;

    // Query SQL che calcola i valori dinamicamente
    final insertQuery = '''
    INSERT INTO spartiti (
      IdBra, titolo, autore, strumento, volume, 
      PercRadice, PercResto, PrimoLink,
      TipoMulti, TipoDocu, ArchivioProvenienza, 
      NumPag, NumOrig, IdVolume, IdAutore
    )
    SELECT 
      IdBra,
      titolo,
      autore,
      strumento,
      volume,
      -- PercRadice calcolata dinamicamente
      ${isWindows ? 'PercRadice' : isAndroid ? "'/storage/emulated/0/'" : "'/'"} as PercRadice,
      -- PercResto calcolato dinamicamente
      ${isWindows ? 'PercResto' : "REPLACE(PercResto, '\\\\', '/')"} as PercResto,
      -- PrimoLink calcolato dinamicamente
      ${isWindows ? 'PrimoLink' :
    isAndroid ? "'/storage/emulated/0/' || REPLACE(PercResto, '\\\\', '/') || volume" :
    "'/' || REPLACE(PercResto, '\\\\', '/') || volume"} as PrimoLink,
      TipoMulti,
      TipoDocu,
      ArchivioProvenienza,
      NumPag,
      NumOrig,
      IdVolume,
      IdAutore
    FROM spartiti
  ''';

    // ✅ STAMPA LA QUERY ESATTA CHE VERRA' ESEGUITA
    debugPrint('\n🚀 QUERY SQL CHE VERRA\' ESEGUITA:');
    debugPrint('================================');
    debugPrint(insertQuery);
    debugPrint('\n⚙️ PARAMETRI DI SISTEMA:');
    debugPrint('   - isWindows: $isWindows');
    debugPrint('   - isAndroid: $isAndroid');
    debugPrint('   - Altri SO: ${!isWindows && !isAndroid}');

    // Test con un record per verificare
    final testRecord = await tempDb.rawQuery('SELECT * FROM spartiti LIMIT 1');
    if (testRecord.isNotEmpty) {
      debugPrint('\n🧪 TEST SU PRIMO RECORD:');
      final record = testRecord.first;
      debugPrint('   - PercRadice originale: ${record['PercRadice']}');
      debugPrint('   - PercResto originale: ${record['PercResto']}');
      debugPrint('   - volume: ${record['volume']}');

      // Calcola manualmente per verifica
      final percRadiceCalc = isWindows
          ? (record['PercRadice']?.toString() ?? '')
          : isAndroid ? '/storage/emulated/0/' : '/';

      final percRestoCalc = isWindows
          ? (record['PercResto']?.toString() ?? '')
          : (record['PercResto']?.toString() ?? '').replaceAll(r'\', '/');

      final primoLinkCalc = isWindows
          ? (record['PrimoLink']?.toString() ?? '')
          : '$percRadiceCalc$percRestoCalc${record['volume']}';

      debugPrint('   - PercRadice calcolata: $percRadiceCalc');
      debugPrint('   - PercResto calcolato: $percRestoCalc');
      debugPrint('   - PrimoLink calcolato: $primoLinkCalc');
    }

    // Esegui la query
    final result = await db.rawQuery(insertQuery);

    // Conta i record inseriti
    final countResult = await db.rawQuery('SELECT COUNT(*) as count FROM spartiti');
    final count = countResult.first['count'] as int? ?? 0;

    debugPrint('\n✅ QUERY ESEGUITA CON SUCCESSO');
    debugPrint('   - Record inseriti: $count');

    await tempDb.close();
  }
  Map<String, dynamic> _calcolaEPreparaRecord(Map<String, dynamic> record) {
    final isWindows = Platform.isWindows;
    final isAndroid = Platform.isAndroid;

    // Valori originali dall'asset
    final percRadiceAsset = record['PercRadice']?.toString() ?? '';
    final percRestoAsset = record['PercResto']?.toString() ?? '';
    final volume = record['volume']?.toString() ?? '';
    final primoLinkAsset = record['PrimoLink']?.toString() ?? '';

    // ✅ CALCOLO PercRadice
    String percRadiceCalcolato;
    if (isWindows) {
      // Windows: usa il percorso dall'asset
      percRadiceCalcolato = percRadiceAsset;
    } else {
      // Android/Altri: usa percorso standard
      if (isAndroid) {
        percRadiceCalcolato = '/storage/emulated/0/';
      } else {
        // Altri SO (Linux, macOS, iOS)
        percRadiceCalcolato = '/';
      }
    }

    // ✅ CALCOLO PercResto
    String percRestoCalcolato = percRestoAsset;
    if (!isWindows) {
      // Converti barre per SO non-Windows: \ -> /
      percRestoCalcolato = percRestoAsset.replaceAll(r'\', '/');
    }

    // ✅ CALCOLO PrimoLink
    String primoLinkCalcolato;
    if (percRadiceCalcolato.isNotEmpty &&
        percRestoCalcolato.isNotEmpty &&
        volume.isNotEmpty) {
      // Costruisci: PercRadiceCalcolato + PercRestoCalcolato + volume
      primoLinkCalcolato = '$percRadiceCalcolato$percRestoCalcolato$volume';
    } else {
      // Fallback al valore originale
      primoLinkCalcolato = primoLinkAsset;
    }

    // ✅ Costruisci record finale
    return {
      'IdBra': record['IdBra'],
      'titolo': record['titolo'] ?? '',
      'autore': record['autore'] ?? '',
      'strumento': record['strumento'] ?? '',
      'volume': volume,
      'PercRadice': percRadiceCalcolato,      // ✅ SOSTITUITO con valore calcolato
      'PercResto': percRestoCalcolato,        // ✅ SOSTITUITO con valore calcolato
      'PrimoLink': primoLinkCalcolato,        // ✅ SOSTITUITO con valore calcolato
      'TipoMulti': record['TipoMulti'] ?? '',
      'TipoDocu': record['TipoDocu'] ?? '',
      'ArchivioProvenienza': record['ArchivioProvenienza'] ?? '',
      'NumPag': record['NumPag'] ?? 0,
      'NumOrig': record['NumOrig'] ?? 0,
      'IdVolume': record['IdVolume']?.toString() ?? '',
      'IdAutore': record['IdAutore']?.toString() ?? '',
    };
  }
  Future<void> syncAllCatalogCounts() async {
    try {
      if (_dbGlobale == null) {
        debugPrint('âŒ Database globale non disponibile');
        return;
      }

      debugPrint('\nðŸ”„ Sincronizzazione conteggi cataloghi');
      debugPrint('=====================================');

      final cataloghi = await _dbGlobale!.query('elenco_cataloghi');

      for (final catalogo in cataloghi) {
        final dbName = catalogo['nome_file_db'] as String?;
        final nomeCatalogo = catalogo['nome_catalogo'] as String? ?? 'Sconosciuto';

        if (dbName != null && dbName.isNotEmpty) {
          try {
            final dbPath = p.join(_databasePath, dbName);

            if (await File(dbPath).exists()) {
              final db = await openDatabase(dbPath, readOnly: true);
final countResult = await db.rawQuery('SELECT COUNT(*) as count FROM spartiti');
final count = countResult.first['count'] as int? ?? 0;
// await db.close(); //  RIMOSSO - causava chiusure accidentali

              await _updateCatalogCount(dbName, count);

              debugPrint('âœ… $nomeCatalogo ($dbName): $count brani');
            } else {
              debugPrint('âš ï¸ $nomeCatalogo: database non trovato');
              await _updateCatalogCount(dbName, 0);
            }
          } catch (e) {
            debugPrint('âŒ Errore sincronizzazione $nomeCatalogo: $e');
          }
        }
      }

      debugPrint('âœ… Sincronizzazione conteggi completata');

    } catch (e) {
      debugPrint('âŒ Errore sincronizzazione globale: $e');
    }
  }

  Future<void> createCatalogoDatabase(String dbName) async {
    final dbPath = p.join(_databasePath, dbName);
    final db = await openDatabase(dbPath, version: 1, onCreate: _creaSchemaCatalogoCompleto);
    await db.close();
    debugPrint('âœ… Database catalogo creato: $dbName');
  }

  Future<void> _creaSchemaCatalogoCompleto(Database db, int version) async {
    debugPrint('ðŸ—ï¸ Creazione schema catalogo COMPLETO...');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS spartiti (
        IdBra INTEGER PRIMARY KEY AUTOINCREMENT,
        titolo TEXT, 
        autore TEXT, 
        strumento TEXT, 
        volume TEXT, 
        PercRadice TEXT, 
        PercResto TEXT, 
        PrimoLink TEXT, 
        TipoMulti TEXT, 
        TipoDocu TEXT, 
        ArchivioProvenienza TEXT, 
        NumPag INTEGER, 
        NumOrig INTEGER, 
        IdVolume TEXT, 
        IdAutore TEXT
      )
    ''');

    await db.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS spartiti_fts USING fts5(
        titolo,
        autore,
        volume,
        ArchivioProvenienza,
        content='spartiti',
        content_rowid='IdBra'
      )
    ''');

    await _creaTriggerFTS(db);

    await db.execute('CREATE INDEX IF NOT EXISTS idx_spartiti_titolo ON spartiti(titolo)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_spartiti_autore ON spartiti(autore)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_spartiti_volume ON spartiti(volume)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_spartiti_archivio ON spartiti(ArchivioProvenienza)');

    debugPrint('âœ… Schema catalogo completo creato');
  }

  Future<void> _creaTriggerFTS(Database db) async {
    try {
      await db.execute('DROP TRIGGER IF EXISTS spartiti_ai');
      await db.execute('DROP TRIGGER IF EXISTS spartiti_au');
      await db.execute('DROP TRIGGER IF EXISTS spartiti_ad');

      await db.execute('''
        CREATE TRIGGER spartiti_ai AFTER INSERT ON spartiti
        BEGIN
          INSERT INTO spartiti_fts(rowid, titolo, autore, volume, ArchivioProvenienza)
          VALUES (new.IdBra, new.titolo, new.autore, new.volume, new.ArchivioProvenienza);
        END
      ''');

      await db.execute('''
        CREATE TRIGGER spartiti_ad AFTER DELETE ON spartiti
        BEGIN
          INSERT INTO spartiti_fts(spartiti_fts, rowid, titolo, autore, volume, ArchivioProvenienza)
          VALUES('delete', old.IdBra, old.titolo, old.autore, old.volume, old.ArchivioProvenienza);
        END
      ''');

      await db.execute('''
        CREATE TRIGGER spartiti_au AFTER UPDATE ON spartiti
        BEGIN
          INSERT INTO spartiti_fts(spartiti_fts, rowid, titolo, autore, volume, ArchivioProvenienza)
          VALUES('delete', old.IdBra, old.titolo, old.autore, old.volume, old.ArchivioProvenienza);
          INSERT INTO spartiti_fts(rowid, titolo, autore, volume, ArchivioProvenienza)
          VALUES (new.IdBra, new.titolo, new.autore, new.volume, new.ArchivioProvenienza);
        END
      ''');

      debugPrint('âœ… Trigger FTS creati');
    } catch (e) {
      debugPrint('âŒ Errore creazione trigger FTS: $e');
    }
  }

  Future<void> risincronizzaFTSCompleta({Function(double)? onProgress}) async {
    if (_activeCatalogDbName.isEmpty) {
      debugPrint('âŒ Nessun catalogo attivo');
      return;
    }

    try {
      debugPrint('\nðŸŽ¯ REINDICIZZAZIONE FTS MANUALE');
      debugPrint('===============================');

      final dbPath = p.join(_databasePath, _activeCatalogDbName);
      final db = await openDatabase(dbPath);

      await db.execute('DROP TRIGGER IF EXISTS spartiti_ai');
      await db.execute('DROP TRIGGER IF EXISTS spartiti_au');
      await db.execute('DROP TRIGGER IF EXISTS spartiti_ad');

      await db.execute('DELETE FROM spartiti_fts');

      final countResult = await db.rawQuery('SELECT COUNT(*) as count FROM spartiti');
      final total = countResult.first['count'] as int? ?? 0;

      debugPrint('ðŸ”„ Ricopiando $total record...');

      int reindexed = 0;
      await db.transaction((txn) async {
        for (int i = 0; i < total; i += 100) {
          final batchResult = await txn.rawQuery('''
          SELECT IdBra, titolo, autore, volume, ArchivioProvenienza 
          FROM spartiti 
          LIMIT 100 OFFSET $i
        ''');

          for (final spartito in batchResult) {
            await txn.insert('spartiti_fts', {
              'rowid': spartito['IdBra'],
              'titolo': spartito['titolo'] ?? '',
              'autore': spartito['autore'] ?? '',
              'volume': spartito['volume'] ?? '',
              'ArchivioProvenienza': spartito['ArchivioProvenienza'] ?? ''
            });
            reindexed++;

            if (onProgress != null && total > 0) {
              onProgress(reindexed / total);
            }
          }

          if (reindexed % 1000 == 0) {
            debugPrint('   ðŸ“¦ Reindicizzati $reindexed/$total record...');
          }
        }
      });

      await _updateCatalogCount(_activeCatalogDbName, total);

      await _creaTriggerFTS(db);

// await db.close(); //  RIMOSSO - il database è già gestito da _dbCatalogoAttivo

      debugPrint('âœ… Reindicizzazione completata: $reindexed record');
      debugPrint('ðŸ“Š Conteggio aggiornato: $total brani nel catalogo');

      notifyListeners();

    } catch (e) {
      debugPrint('âŒ Errore reindicizzazione: $e');
    }
  }

  // ============================ METODI DI RICERCA ============================

  Future<List<Map<String, dynamic>>> searchFTS(String query) async {
    debugPrint('\nðŸŽ¯ INIZIO RICERCA FTS - Stato: ${_dbCatalogoAttivo?.isOpen ?? "null"}');

    // FORZA RIAPERTURA SE NECESSARIO
    if (_dbCatalogoAttivo == null || !_dbCatalogoAttivo!.isOpen) {
      debugPrint('ðŸ”„ Riapertura database per ricerca...');
      await _caricaCatalogoAttivo();

      if (_dbCatalogoAttivo == null || !_dbCatalogoAttivo!.isOpen) {
        debugPrint('âŒ CRITICO: Impossibile aprire database');
        return [];
      }
    }
    if (_dbCatalogoAttivo == null) {
      debugPrint('âŒ Database catalogo non caricato');
      return [];
    }

    if (query.isEmpty) {
      debugPrint('âš ï¸ Query vuota');
      return [];
    }

    try {
      debugPrint('\nðŸ”ðŸ”ðŸ” RICERCA FTS INIZIATA ðŸ”ðŸ”ðŸ”');
      debugPrint('Query: "$query"');
      debugPrint('Database attivo: $_activeCatalogDbName');

      final countSpartiti = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti');
      final countFTS = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti_fts');

      final numSpartiti = countSpartiti.first['count'] as int? ?? 0;
      final numFTS = countFTS.first['count'] as int? ?? 0;

      debugPrint('ðŸ“Š Stato database:');
      debugPrint('   - Record in spartiti: $numSpartiti');
      debugPrint('   - Record in spartiti_fts: $numFTS');

      if (numSpartiti == 0) {
        debugPrint('âš ï¸ Database spartiti vuoto!');
        return [];
      }

      if (numFTS == 0) {
        debugPrint('âš ï¸ Tabella FTS vuota! Ricerca non funzionerÃ .');
        debugPrint('ðŸ’¡ Usare il bottone "Reindicizza FTS"');
        return await _searchFallback(query);
      }

      final ftsQuery = '''
        SELECT s.* 
        FROM spartiti s
        JOIN spartiti_fts f ON s.IdBra = f.rowid
        WHERE spartiti_fts MATCH ?
        ORDER BY rank
        LIMIT 100
      ''';

      debugPrint('ðŸ“ Query FTS eseguita:');
      debugPrint('   SQL: $ftsQuery');
      debugPrint('   Parametri: ["$query"]');

      final stopwatch = Stopwatch()..start();
      final results = await _dbCatalogoAttivo!.rawQuery(ftsQuery, [query]);
      stopwatch.stop();

      debugPrint('â±ï¸  Tempo esecuzione: ${stopwatch.elapsedMilliseconds}ms');
      debugPrint('ðŸ“Š Risultati trovati: ${results.length}');

      if (results.isNotEmpty) {
        debugPrint('ðŸŽ¯ PRIMI 5 RISULTATI:');
        for (int i = 0; i < results.length && i < 5; i++) {
          final result = results[i];
          debugPrint('   ${i + 1}. ${result['titolo']} - ${result['autore']} (ID: ${result['IdBra']})');
        }
      } else {
        debugPrint('ðŸ˜ž Nessun risultato trovato');

        try {
          final testQuery = '''
            SELECT rowid, titolo, autore 
            FROM spartiti_fts 
            WHERE spartiti_fts MATCH ?
            LIMIT 10
          ''';

          final testResults = await _dbCatalogoAttivo!.rawQuery(testQuery, [query]);
          debugPrint('   Risultati diretti FTS: ${testResults.length}');

          if (testResults.isNotEmpty) {
            debugPrint('   ðŸ’¡ FTS funziona ma il JOIN potrebbe avere problemi');
          }
        } catch (e) {
          debugPrint('   âŒ Errore query alternativa: $e');
        }
      }

      debugPrint('ðŸ”ðŸ”ðŸ” RICERCA FTS COMPLETATA ðŸ”ðŸ”ðŸ”\n');

      return results;

    } catch (e, stackTrace) {
      debugPrint('âŒâŒâŒ ERRORE RICERCA FTS âŒâŒâŒ');
      debugPrint('Errore: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('Tentativo ricerca fallback...');

      return await _searchFallback(query);
    }
  }

  Future<List<Map<String, dynamic>>> _searchFallback(String query) async {
    debugPrint('\nðŸ”„ ATTIVAZIONE RICERCA FALLBACK');

    if (_dbCatalogoAttivo == null) {
      debugPrint('âŒ Database non disponibile per fallback');
      return [];
    }

    try {
      final searchTerm = '%$query%';
      final fallbackQuery = '''
        SELECT * FROM spartiti 
        WHERE titolo LIKE ? OR autore LIKE ? OR volume LIKE ? OR ArchivioProvenienza LIKE ?
        LIMIT 100
      ''';

      debugPrint('ðŸ“ Query fallback:');
      debugPrint('   SQL: $fallbackQuery');
      debugPrint('   Parametri: ["$searchTerm", "$searchTerm", "$searchTerm", "$searchTerm"]');

      final stopwatch = Stopwatch()..start();
      final results = await _dbCatalogoAttivo!.rawQuery(
          fallbackQuery,
          [searchTerm, searchTerm, searchTerm, searchTerm]
      );
      stopwatch.stop();

      debugPrint('â±ï¸  Tempo fallback: ${stopwatch.elapsedMilliseconds}ms');
      debugPrint('ðŸ“Š Risultati fallback: ${results.length}');

      if (results.isNotEmpty) {
        debugPrint('ðŸŽ¯ PRIMI 3 RISULTATI FALLBACK:');
        for (int i = 0; i < results.length && i < 3; i++) {
          final result = results[i];
          debugPrint('   ${i + 1}. ${result['titolo']} - ${result['autore']}');
        }
      }

      debugPrint('ðŸ”„ RICERCA FALLBACK COMPLETATA\n');

      return results;
    } catch (e) {
      debugPrint('âŒ Errore ricerca fallback: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> getFTSStatus() async {
    if (_dbCatalogoAttivo == null) {
      return {'status': 'error', 'message': 'Database non caricato'};
    }

    try {
      final countSpartiti = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti');
      final countFTS = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti_fts');

      final numSpartiti = countSpartiti.first['count'] as int? ?? 0;
      final numFTS = countFTS.first['count'] as int? ?? 0;

      return {
        'status': 'ok',
        'spartiti_count': numSpartiti,
        'fts_count': numFTS,
        'synced': numSpartiti == numFTS,
        'difference': (numSpartiti - numFTS).abs(),
        'needs_reindex': numSpartiti != numFTS,
        'message': numSpartiti == numFTS
            ? 'âœ… FTS sincronizzata ($numSpartiti record)'
            : 'âš ï¸ FTS non sincronizzata: $numSpartiti spartiti vs $numFTS in FTS'
      };
    } catch (e) {
      return {'status': 'error', 'message': 'Errore verifica FTS: $e'};
    }
  }

  // ============================ METODI DI IMPORT CSV BASE ============================

  Future<int> importFromCsv(String csvPath, String targetDbName) async {
    debugPrint('\nðŸ“¥ðŸ“¥ðŸ“¥ INIZIO IMPORT CSV BASE ðŸ“¥ðŸ“¥ðŸ“¥');
    debugPrint('Percorso CSV: $csvPath');
    debugPrint('Database destinazione: $targetDbName');

    if (targetDbName == _vecchioDbName) {
      throw Exception('Importazione su VecchioDb.db non permessa. Crea un nuovo catalogo.');
    }

    try {
      final dbPath = p.join(_databasePath, targetDbName);
      final db = await openDatabase(dbPath);

      await _verifyTableStructure(db);

      final csvFile = File(csvPath);
      if (!await csvFile.exists()) {
        debugPrint('âŒ File CSV non trovato');
        await db.close();
        return 0;
      }

      String csvContent;
      try {
        csvContent = await csvFile.readAsString(encoding: utf8);
      } catch (_) {
        csvContent = await csvFile.readAsString(encoding: latin1);
      }

      if (csvContent.startsWith('\uFEFF')) {
        csvContent = csvContent.substring(1);
      }

      final lines = csvContent
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();

      if (lines.isEmpty) {
        debugPrint('âš ï¸ File CSV vuoto');
        await db.close();
        return 0;
      }

      debugPrint('ðŸ“„ Righe CSV trovate: ${lines.length}');

      final firstLine = lines[0];
      final separator = firstLine.contains(';') ? ';' : ',';
      debugPrint('ðŸ”¤ Separatore rilevato: "$separator"');

      List<String> headers = _parseCsvLine(firstLine, separator);
      headers = headers.map((h) => h.trim().replaceAll('"', '')).toList();

      debugPrint('ðŸ“‹ Colonne CSV (${headers.length}):');
      for (int i = 0; i < headers.length; i++) {
        debugPrint('   $i. "${headers[i]}"');
      }

      final requiredFields = {
        'titolo': ['titolo', 'Titolo', 'TITOLO', 'Title', 'Nome'],
        'volume': ['volume', 'Volume', 'VOLUME', 'Tomo'],
        'NumPag': ['NumPag', 'Pagine', 'Pages', 'NumeroPagine', 'numpag'],
        'PercResto': ['PercResto', 'Percorso', 'percorso', 'Path', 'PATH', 'File', 'NomeFile']
      };

      final columnIndices = <String, int>{};
      for (final entry in requiredFields.entries) {
        final dbColumn = entry.key;
        final possibleNames = entry.value;

        int? foundIndex;
        for (int i = 0; i < headers.length; i++) {
          if (possibleNames.contains(headers[i])) {
            foundIndex = i;
            break;
          }
        }

        if (foundIndex != null) {
          columnIndices[dbColumn] = foundIndex;
          debugPrint('âœ… "${dbColumn}" trovato alla colonna ${foundIndex} (${headers[foundIndex]})');
        } else {
          debugPrint('âŒ "${dbColumn}" NON TROVATO! Nomi cercati: $possibleNames');
        }
      }

      if (columnIndices.length < requiredFields.length) {
        debugPrint('âš ï¸ Mancano alcune colonne obbligatorie. VerrÃ  usato un valore di default.');
      }

      final optionalFields = {
        'IdBra': ['IdBra', 'ID', 'id', 'Codice'],
        'autore': ['autore', 'Autore', 'AUTORE', 'Author', 'Compositore'],
        'strumento': ['strumento', 'Strumento', 'Instrument'],
        'PercRadice': ['PercRadice', 'PercorsoRadice', 'RootPath'],
        'PrimoLink': ['PrimoLink', 'Link', 'URL'],
        'TipoMulti': ['TipoMulti', 'TipoMultipla'],
        'TipoDocu': ['TipoDocu', 'Tipo', 'TipoDocumento'],
        'ArchivioProvenienza': ['ArchivioProvenienza', 'Archivio', 'archivio', 'Provenienza', 'Source'],
        'NumOrig': ['NumOrig', 'Originali', 'NumOriginali'],
        'IdVolume': ['IdVolume', 'IDVolume'],
        'IdAutore': ['IdAutore', 'IDAutore']
      };

      final optionalIndices = <String, int>{};
      for (final entry in optionalFields.entries) {
        final dbColumn = entry.key;
        final possibleNames = entry.value;

        for (int i = 0; i < headers.length; i++) {
          if (possibleNames.contains(headers[i])) {
            optionalIndices[dbColumn] = i;
            debugPrint('   "${dbColumn}" trovato alla colonna $i (${headers[i]})');
            break;
          }
        }
      }

      await _disableTriggers(db);
      await db.execute('DELETE FROM spartiti_fts');

      int importedCount = 0;
      int errorCount = 0;
      const int batchSize = 500;
      var batch = db.batch();

      debugPrint('\nðŸ”„ Inizio importazione...');

      for (int i = 1; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) continue;

        try {
          List<String> values = _parseCsvLine(line, separator);
          values = values.map((v) => v.trim().replaceAll('"', '')).toList();

          if (values.length < headers.length) {
            if (errorCount < 5) {
              debugPrint('âš ï¸ Riga $i: Troppo pochi valori (${values.length} vs ${headers.length})');
            }
            errorCount++;
            continue;
          }

          final record = <String, dynamic>{
            'titolo': 'Senza titolo',
            'volume': 'Senza volume',
            'NumPag': 0,
            'PercResto': ''
          };

          if (columnIndices.containsKey('titolo') &&
              columnIndices['titolo']! < values.length &&
              values[columnIndices['titolo']!].isNotEmpty) {
            record['titolo'] = values[columnIndices['titolo']!];
          }

          if (columnIndices.containsKey('volume') &&
              columnIndices['volume']! < values.length &&
              values[columnIndices['volume']!].isNotEmpty) {
            record['volume'] = values[columnIndices['volume']!];
          }

          if (columnIndices.containsKey('NumPag') &&
              columnIndices['NumPag']! < values.length &&
              values[columnIndices['NumPag']!].isNotEmpty) {
            final numpagStr = values[columnIndices['NumPag']!];
            record['NumPag'] = int.tryParse(numpagStr) ?? 0;
          }

          if (columnIndices.containsKey('PercResto') &&
              columnIndices['PercResto']! < values.length) {
            record['PercResto'] = values[columnIndices['PercResto']!];
          }

          for (final entry in optionalIndices.entries) {
            final dbColumn = entry.key;
            final colIndex = entry.value;

            if (colIndex < values.length && values[colIndex].isNotEmpty) {
              if (dbColumn == 'NumOrig') {
                record[dbColumn] = int.tryParse(values[colIndex]) ?? 0;
              } else {
                record[dbColumn] = values[colIndex];
              }
            }
          }

          batch.insert('spartiti', record, conflictAlgorithm: ConflictAlgorithm.replace);
          importedCount++;

          if (importedCount % batchSize == 0) {
            debugPrint('ðŸ“¦ Commit batch di $batchSize record...');
            await batch.commit(noResult: true);
            batch = db.batch();
          }

          if (importedCount % 1000 == 0) {
            debugPrint('   Importati $importedCount record...');
          }

        } catch (e) {
          errorCount++;
          if (errorCount <= 10) {
            debugPrint('âŒ Errore riga $i: ${e.toString().split('\n').first}');
          }
          continue;
        }
      }

      debugPrint('ðŸ“¦ Commit batch finale...');
      await batch.commit(noResult: true);

      await _enableTriggers(db);
      await _rebuildFTS(db);

      final countAfter = await db.rawQuery('SELECT COUNT(*) as count FROM spartiti');
final recordsAfter = countAfter.first['count'] as int? ?? 0;

// await db.close(); //  RIMOSSO - mantiene il database aperto

      debugPrint('\nâœ…âœ…âœ… IMPORT CSV COMPLETATO âœ…âœ…âœ…');
      debugPrint('ðŸ“Š Statistiche:');
      debugPrint('   - Righe CSV: ${lines.length - 1}');
      debugPrint('   - Record importati: $importedCount');
      debugPrint('   - Record nel database: $recordsAfter');
      debugPrint('   - Errori: $errorCount');
      debugPrint('   - Successo: ${lines.length > 1 ? (importedCount / (lines.length - 1) * 100).toStringAsFixed(1) : 0}%');

      await _updateCatalogCount(targetDbName, recordsAfter);

      return importedCount;

    } catch (e, stackTrace) {
      debugPrint('âŒâŒâŒ ERRORE IMPORT CSV âŒâŒâŒ');
      debugPrint('Errore: $e');
      debugPrint('Stack trace: $stackTrace');
      return 0;
    }
  }

  // ============================ METODI ESPORTAZIONE CSV ============================

  IOSink _createCsvSink(String filePath) {
    final file = File(filePath);
    final sink = file.openWrite(encoding: utf8);
    sink.add([0xEF, 0xBB, 0xBF]);
    return sink;
  }

  bool _containsNonAscii(String text) {
    for (int i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) > 127) {
        return true;
      }
    }
    return false;
  }

  String _escapeCsvField(String field) {
    if (field.isEmpty) return '';

    field = field.trim();

    if (field.contains(';') ||
        field.contains('"') ||
        field.contains('\n') ||
        field.contains('\r') ||
        field.contains(',') ||
        field.startsWith(' ') ||
        field.endsWith(' ') ||
        _containsNonAscii(field)) {

      field = field.replaceAll('"', '""');
      return '"$field"';
    }

    return field;
  }

  void _writeCsvRow(IOSink sink, List<String> fields) {
    final escapedFields = fields.map(_escapeCsvField).toList();
    sink.write(escapedFields.join(';'));
    sink.write('\n');
  }

  Future<String?> exportFullCatalogToCsv() async {
    print('\n🎯🎯🎯 exportFullCatalogToCsv() CHIAMATO 🎯🎯🎯');
    print('🕐 Timestamp: ${DateTime.now()}');
    print('📁 Database attivo: $_activeCatalogDbName');

    try {
      if (_dbCatalogoAttivo == null) {
        print('❌ Database catalogo non caricato');
        return null;
      }

      // DEBUG: Conta i record totali
      print('\n🔍 STATISTICHE DATABASE:');
      final countQuery = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti');
      final totalCount = countQuery.first['count'] as int? ?? 0;
      print('📊 Record totali nel database: $totalCount');

      final volumeCountQuery = await _dbCatalogoAttivo!.rawQuery(
          "SELECT COUNT(*) as count FROM spartiti WHERE tipodocu = 'V'"
      );
      final volumeCount = volumeCountQuery.first['count'] as int? ?? 0;
      print('📚 Record di tipo volume (V): $volumeCount');

      final braniCountQuery = await _dbCatalogoAttivo!.rawQuery(
          "SELECT COUNT(*) as count FROM spartiti WHERE tipodocu = 'brano'"
      );
      final braniCount = braniCountQuery.first['count'] as int? ?? 0;
      print('🎵 Record di tipo brano: $braniCount');

      // DEBUG: Lista dei volumi unici
      final volumiUniciQuery = await _dbCatalogoAttivo!.rawQuery(
          "SELECT DISTINCT volume FROM spartiti WHERE volume IS NOT NULL AND volume != '' AND tipodocu = 'V' ORDER BY volume"
      );
      print('📖 Volumi unici (tipo V): ${volumiUniciQuery.length}');
      if (volumiUniciQuery.length <= 10) {
        for (final row in volumiUniciQuery) {
          print('   - "${row['volume']}"');
        }
      }

      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'catalogo_completo_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      print('\n📄 Creazione file CSV:');
      print('   - Nome: $fileName');
      print('   - Percorso: $filePath');

      final sink = _createCsvSink(filePath);

      final headers = [
        'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
        'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
        'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto'
      ];

      _writeCsvRow(sink, headers);
      print('✅ Intestazioni scritte: ${headers.length} colonne');

      // QUERY PER ESPORTAZIONE COMPLETA
      final query = '''
      SELECT * FROM spartiti 
      ORDER BY 
        ArchivioProvenienza COLLATE NOCASE ASC,
        volume COLLATE NOCASE ASC,
        CASE TipoDocu 
          WHEN 'V' THEN 1
          WHEN 'brano' THEN 2
          ELSE 3
        END,
        NumPag ASC,
        titolo COLLATE NOCASE ASC
    ''';

      print('\n🔍 Query eseguita per catalogo completo:');
      print('   SQL: $query');

      final stopwatch = Stopwatch()..start();
      final results = await _dbCatalogoAttivo!.rawQuery(query);
      stopwatch.stop();

      print('⏱️ Tempo esecuzione query: ${stopwatch.elapsedMilliseconds}ms');
      print('📊 Risultati query: ${results.length} record');

      // DEBUG: Analisi primi record
      if (results.isNotEmpty) {
        print('\n📄 ANALISI PRIMI RECORD:');
        for (int i = 0; i < math.min(5, results.length); i++) {
          final row = results[i];
          print('   ${i+1}. ID:${row['IdBra']} | Tipo:"${row['TipoDocu']}" | Volume:"${row['volume']}" | Titolo:"${row['titolo']}"');
        }

        // DEBUG: Conta per tipo documento
        final tipiDocu = <String, int>{};
        for (final row in results) {
          final tipo = row['TipoDocu']?.toString() ?? 'unknown';
          tipiDocu[tipo] = (tipiDocu[tipo] ?? 0) + 1;
        }
        print('\n📊 DISTRIBUZIONE PER TIPO DOCU:');
        tipiDocu.forEach((tipo, count) {
          print('   - $tipo: $count record');
        });
      }

      int count = 0;
      print('\n📝 Scrittura record nel CSV...');
      for (final row in results) {
        final csvRow = headers.map((header) {
          final value = row[header]?.toString() ?? '';
          return value;
        }).toList();

        _writeCsvRow(sink, csvRow);
        count++;

        if (count == 1) {
          print('🧪 Primo record scritto:');
          for (int i = 0; i < headers.length; i++) {
            print('   ${headers[i]}: "${csvRow[i]}"');
          }
        }

        if (count % 500 == 0) {
          print('📊 Scritti $count record...');
        }
      }

      await sink.flush();
      await sink.close();

      final file = File(filePath);
      final stats = file.statSync();

      print('\n✅ ESPORTAZIONE COMPLETA TERMINATA');
      print('📊 Statistiche finali:');
      print('   - Record esportati: $count');
      print('   - Record totali nel DB: $totalCount');
      print('   - Dimensione file: ${stats.size} bytes');
      print('   - Percorso file: $filePath');
      print('   - File esiste: ${await file.exists()}');

      if (count != totalCount) {
        print('⚠️ ATTENZIONE: Record esportati ($count) ≠ Record totali ($totalCount)');
      }

      return filePath;
    } catch (e, stackTrace) {
      print('\n❌❌❌ ERRORE ESPORTAZIONE COMPLETA ❌❌❌');
      print('Errore: $e');
      print('Stack trace: $stackTrace');
      return null;
    }
  }

  Future<String?> exportVolumeToCsv(String volume) async {
    print('\n📚📚📚 exportVolumeToCsv() CHIAMATO 📚📚📚');
    print('🎯 Parametro volume ricevuto: "$volume"');
    print('🕐 Timestamp: ${DateTime.now()}');

    try {
      if (_dbCatalogoAttivo == null) {
        print('❌ Database catalogo non caricato');
        return null;
      }

      // DEBUG: Verifica che tipo di chiamata è
      print('\n🔍 VERIFICA CHIAMATA:');
      if (volume.contains('catalogo_completo')) {
        print('⚠️ ATTENZIONE: Sembra una chiamata per catalogo completo!');
      }

      if (volume == '' || volume.isEmpty) {
        print('⚠️ ATTENZIONE: Parametro volume vuoto!');
      }

      final tempDir = await getTemporaryDirectory();
      final safeName = _sanitizeFileName(volume);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'volume_${safeName}_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      print('📄 Creazione file CSV per volume:');
      print('   - Nome: $fileName');
      print('   - Percorso: $filePath');
      print('   - Volume sanitizzato: $safeName');

      final sink = _createCsvSink(filePath);

      final headers = [
        'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
        'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
        'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto'
      ];

      _writeCsvRow(sink, headers);
      print('✅ Intestazioni scritte: ${headers.length} colonne');

      // QUERY PER VOLUME SPECIFICO
      final query = '''
      SELECT * FROM spartiti 
      WHERE volume LIKE ? 
      ORDER BY 
        ArchivioProvenienza COLLATE NOCASE ASC,
        CASE TipoDocu 
          WHEN 'V' THEN 1
          WHEN 'brano' THEN 2
          ELSE 3
        END,
        NumPag ASC,
        titolo COLLATE NOCASE ASC
    ''';

      final searchTerm = '%$volume%';

      print('\n🔍 Query eseguita per volume:');
      print('   SQL: $query');
      print('   Parametro: "$searchTerm"');

      final stopwatch = Stopwatch()..start();
      final results = await _dbCatalogoAttivo!.rawQuery(query, [searchTerm]);
      stopwatch.stop();

      print('⏱️ Tempo esecuzione query: ${stopwatch.elapsedMilliseconds}ms');
      print('📊 Risultati query: ${results.length} record');

      // DEBUG: Conta record per tipo
      if (results.isNotEmpty) {
        print('\n📊 ANALISI RISULTATI:');
        final tipiDocu = <String, int>{};
        final volumiUnici = <String>{};

        for (final row in results) {
          final tipo = row['TipoDocu']?.toString() ?? 'unknown';
          tipiDocu[tipo] = (tipiDocu[tipo] ?? 0) + 1;

          final vol = row['volume']?.toString() ?? '';
          if (vol.isNotEmpty) volumiUnici.add(vol);
        }

        print('   - Record totali: ${results.length}');
        print('   - Volumi diversi trovati: ${volumiUnici.length}');
        if (volumiUnici.length <= 5) {
          for (final vol in volumiUnici) {
            print('     • "$vol"');
          }
        }

        print('   - Distribuzione per tipo:');
        tipiDocu.forEach((tipo, count) {
          print('     • $tipo: $count record');
        });

        // Stampa primi 3 record
        print('\n📄 PRIMI 3 RECORD TROVATI:');
        for (int i = 0; i < math.min(3, results.length); i++) {
          final row = results[i];
          print('   ${i+1}. ID:${row['IdBra']} | Tipo:"${row['TipoDocu']}" | Volume:"${row['volume']}"');
        }
      }

      int count = 0;
      print('\n📝 Scrittura record nel CSV...');
      for (final row in results) {
        final csvRow = headers.map((header) {
          return row[header]?.toString() ?? '';
        }).toList();

        _writeCsvRow(sink, csvRow);
        count++;

        if (count == 1) {
          print('🧪 Primo record scritto per volume "$volume":');
          print('   - ID: ${row['IdBra']}');
          print('   - Titolo: "${row['titolo']}"');
          print('   - Volume: "${row['volume']}"');
        }

        if (count % 100 == 0) {
          print('📊 Scritti $count record...');
        }
      }

      await sink.flush();
      await sink.close();

      final file = File(filePath);
      final stats = file.statSync();

      print('\n✅ ESPORTAZIONE VOLUME TERMINATA');
      print('📊 Statistiche finali:');
      print('   - Record esportati: $count');
      print('   - Volume cercato: "$volume"');
      print('   - Dimensione file: ${stats.size} bytes');
      print('   - Percorso file: $filePath');

      if (count == 0) {
        print('⚠️ ATTENZIONE: Nessun record trovato per il volume "$volume"');

        // DEBUG: Verifica se ci sono volumi simili
        final volumiSimili = await _dbCatalogoAttivo!.rawQuery(
            "SELECT DISTINCT volume FROM spartiti WHERE volume LIKE ? LIMIT 10",
            ['%${volume.substring(0, math.min(10, volume.length))}%']
        );
        if (volumiSimili.isNotEmpty) {
          print('🔍 Volumi simili nel database:');
          for (final vol in volumiSimili) {
            print('   - "${vol['volume']}"');
          }
        }
      }

      return filePath;
    } catch (e, stackTrace) {
      print('\n❌❌❌ ERRORE ESPORTAZIONE VOLUME ❌❌❌');
      print('Volume: "$volume"');
      print('Errore: $e');
      print('Stack trace: $stackTrace');
      return null;
    }
  }

  Future<String?> exportArchiveToCsv(String archivio) async {
    try {
      if (_dbCatalogoAttivo == null) {
        print('❌ Database catalogo non caricato');
        return null;
      }

      final tempDir = await getTemporaryDirectory();
      final safeName = _sanitizeFileName(archivio);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'archivio_${safeName}_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      final sink = _createCsvSink(filePath);

      final headers = [
        'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
        'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
        'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto'
      ];

      _writeCsvRow(sink, headers);

      // ORDINAMENTO AGGIORNATO
      final results = await _dbCatalogoAttivo!.rawQuery('''
      SELECT * FROM spartiti 
      WHERE ArchivioProvenienza LIKE ? 
      ORDER BY 
        volume COLLATE NOCASE ASC,
        CASE TipoDocu 
          WHEN 'V' THEN 1
          WHEN 'brano' THEN 2
          ELSE 3
        END,
        NumPag ASC,
        titolo COLLATE NOCASE ASC
    ''', ['%$archivio%']);

      int count = 0;
      for (final row in results) {
        final csvRow = headers.map((header) {
          return row[header]?.toString() ?? '';
        }).toList();

        _writeCsvRow(sink, csvRow);
        count++;
      }

      await sink.flush();
      await sink.close();

      print('✅ CSV archivio "$archivio" esportato: $count record');
      return filePath;
    } catch (e) {
      print('❌ Errore esportazione archivio "$archivio": $e');
      return null;
    }
  }

  Future<String?> exportAuthorToCsv(String autore) async {
    try {
      if (_dbCatalogoAttivo == null) {
        print('❌ Database catalogo non caricato');
        return null;
      }

      final tempDir = await getTemporaryDirectory();
      final safeName = _sanitizeFileName(autore);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'autore_${safeName}_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      final sink = _createCsvSink(filePath);

      final headers = [
        'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
        'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
        'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto'
      ];

      _writeCsvRow(sink, headers);

      // ORDINAMENTO AGGIORNATO
      final results = await _dbCatalogoAttivo!.rawQuery('''
      SELECT * FROM spartiti 
      WHERE autore LIKE ? 
      ORDER BY 
        ArchivioProvenienza COLLATE NOCASE ASC,
        volume COLLATE NOCASE ASC,
        CASE TipoDocu 
          WHEN 'V' THEN 1
          WHEN 'brano' THEN 2
          ELSE 3
        END,
        NumPag ASC,
        titolo COLLATE NOCASE ASC
    ''', ['%$autore%']);

      int count = 0;
      for (final row in results) {
        final csvRow = headers.map((header) {
          return row[header]?.toString() ?? '';
        }).toList();

        _writeCsvRow(sink, csvRow);
        count++;
      }

      await sink.flush();
      await sink.close();

      print('✅ CSV autore "$autore" esportato: $count record');
      return filePath;
    } catch (e) {
      print('❌ Errore esportazione autore "$autore": $e');
      return null;
    }
  }

  Future<String?> exportInstrumentToCsv(String strumento) async {
    try {
      if (_dbCatalogoAttivo == null) {
        print('❌ Database catalogo non caricato');
        return null;
      }

      final tempDir = await getTemporaryDirectory();
      final safeName = _sanitizeFileName(strumento);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'strumento_${safeName}_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      final sink = _createCsvSink(filePath);

      final headers = [
        'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
        'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
        'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto'
      ];

      _writeCsvRow(sink, headers);

      // ORDINAMENTO AGGIORNATO
      final results = await _dbCatalogoAttivo!.rawQuery('''
      SELECT * FROM spartiti 
      WHERE strumento LIKE ? 
      ORDER BY 
        ArchivioProvenienza COLLATE NOCASE ASC,
        volume COLLATE NOCASE ASC,
        CASE TipoDocu 
          WHEN 'V' THEN 1
          WHEN 'brano' THEN 2
          ELSE 3
        END,
        NumPag ASC,
        titolo COLLATE NOCASE ASC
    ''', ['%$strumento%']);

      int count = 0;
      for (final row in results) {
        final csvRow = headers.map((header) {
          return row[header]?.toString() ?? '';
        }).toList();

        _writeCsvRow(sink, csvRow);
        count++;
      }

      await sink.flush();
      await sink.close();

      print('✅ CSV strumento "$strumento" esportato: $count record');
      return filePath;
    } catch (e) {
      print('❌ Errore esportazione strumento "$strumento": $e');
      return null;
    }
  }



  Future<String?> exportByVolumeId(String idVolume) async {
    try {
      if (_dbCatalogoAttivo == null) {
        print('âŒ Database catalogo non caricato');
        return null;
      }

      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'id_volume_${idVolume}_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      final sink = _createCsvSink(filePath);

      final headers = [
        'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
        'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
        'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto'
      ];

      _writeCsvRow(sink, headers);

      final results = await _dbCatalogoAttivo!.rawQuery('''
      SELECT * FROM spartiti 
      WHERE IdVolume = ? 
      ORDER BY LOWER(titolo), LOWER(autore), LOWER(strumento)
    ''', [idVolume]);

      int count = 0;
      for (final row in results) {
        final csvRow = headers.map((header) {
          return row[header]?.toString() ?? '';
        }).toList();

        _writeCsvRow(sink, csvRow);
        count++;
      }

      await sink.flush();
      await sink.close();

      print('âœ… CSV ID volume "$idVolume" esportato: $count record');
      return filePath;
    } catch (e) {
      print('âŒ Errore esportazione ID volume "$idVolume": $e');
      return null;
    }
  }

  Future<String?> exportVolumeRecordsToCsv() async {
    try {
      if (_dbCatalogoAttivo == null) {
        print('âŒ Database catalogo non caricato');
        return null;
      }

      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'solo_record_volume_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      final sink = _createCsvSink(filePath);

      final headers = [
        'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
        'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
        'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto'
      ];

      _writeCsvRow(sink, headers);

      final results = await _dbCatalogoAttivo!.rawQuery('''
      SELECT * FROM spartiti 
      WHERE TipoDocu = 'volume' 
      ORDER BY LOWER(volume), LOWER(titolo)
    ''');

      int count = 0;
      for (final row in results) {
        final csvRow = headers.map((header) {
          return row[header]?.toString() ?? '';
        }).toList();

        _writeCsvRow(sink, csvRow);
        count++;
      }

      await sink.flush();
      await sink.close();

      print('âœ… CSV solo record volume esportato: $count record');
      return filePath;
    } catch (e) {
      print('âŒ Errore esportazione solo record volume: $e');
      return null;
    }
  }

  Future<String?> exportPieceRecordsToCsv() async {
    try {
      if (_dbCatalogoAttivo == null) {
        print('âŒ Database catalogo non caricato');
        return null;
      }

      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'solo_record_brani_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      final sink = _createCsvSink(filePath);

      final headers = [
        'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
        'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
        'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto'
      ];

      _writeCsvRow(sink, headers);

      final results = await _dbCatalogoAttivo!.rawQuery('''
      SELECT * FROM spartiti 
      WHERE TipoDocu = 'brano' 
      ORDER BY LOWER(titolo), LOWER(autore), LOWER(strumento)
    ''');

      int count = 0;
      for (final row in results) {
        final csvRow = headers.map((header) {
          return row[header]?.toString() ?? '';
        }).toList();

        _writeCsvRow(sink, csvRow);
        count++;
      }

      await sink.flush();
      await sink.close();

      print('âœ… CSV solo record brani esportato: $count record');
      return filePath;
    } catch (e) {
      print('âŒ Errore esportazione solo record brani: $e');
      return null;
    }
  }

  Future<String?> exportCatalogStatsToCsv() async {
    try {
      if (_dbCatalogoAttivo == null) {
        print('âŒ Database catalogo non caricato');
        return null;
      }

      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'statistiche_catalogo_$timestamp.csv';
      final filePath = p.join(tempDir.path, fileName);

      final sink = _createCsvSink(filePath);

      _writeCsvRow(sink, ['Statistica', 'Valore']);
      _writeCsvRow(sink, ['Data generazione', DateTime.now().toString()]);
      _writeCsvRow(sink, ['Catalogo', _activeCatalogDbName]);

      final totalResult = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti');
      final totalCount = totalResult.first['count'] as int;
      _writeCsvRow(sink, ['Record totali', totalCount.toString()]);

      final volumeResult = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti WHERE TipoDocu = "volume"');
      final volumeCount = volumeResult.first['count'] as int;
      _writeCsvRow(sink, ['Record volume', volumeCount.toString()]);

      final braniResult = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti WHERE TipoDocu = "brano"');
      final braniCount = braniResult.first['count'] as int;
      _writeCsvRow(sink, ['Record brani', braniCount.toString()]);

      final volumiResult = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(DISTINCT volume) as count FROM spartiti WHERE volume IS NOT NULL AND volume != ""');
      final volumiCount = volumiResult.first['count'] as int;
      _writeCsvRow(sink, ['Volumi distinti', volumiCount.toString()]);

      final autoriResult = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(DISTINCT autore) as count FROM spartiti WHERE autore IS NOT NULL AND autore != ""');
      final autoriCount = autoriResult.first['count'] as int;
      _writeCsvRow(sink, ['Autori distinti', autoriCount.toString()]);

      await sink.flush();
      await sink.close();

      print('âœ… Statistiche CSV esportate');
      return filePath;
    } catch (e) {
      print('âŒ Errore esportazione statistiche: $e');
      return null;
    }
  }



  Future<void> testAllExportMethods() async {
    print('\n🧪🧪🧪 TEST TUTTI I METODI DI ESPORTAZIONE 🧪🧪🧪');
    print('==============================================');

    if (_dbCatalogoAttivo == null) {
      print('❌ Database non caricato');
      return;
    }

    // 1. Test catalogo completo
    print('\n1. TEST ESPORTAZIONE COMPLETA:');
    try {
      final result = await exportFullCatalogToCsv();
      print('   ✅ Completo: ${result != null ? "OK" : "FAILED"}');
    } catch (e) {
      print('   ❌ Completo: $e');
    }

    // 2. Test per volume (prendi primo volume disponibile)
    print('\n2. TEST ESPORTAZIONE PER VOLUME:');
    try {
      final volumes = await getDistinctVolumes();
      if (volumes.isNotEmpty) {
        final firstVolume = volumes.first;
        print('   🔍 Test con volume: "$firstVolume"');
        final result = await exportVolumeToCsv(firstVolume);
        print('   ✅ Volume: ${result != null ? "OK" : "FAILED"}');
      } else {
        print('   ⚠️ Nessun volume trovato');
      }
    } catch (e) {
      print('   ❌ Volume: $e');
    }

    // 3. Test per archivio
    print('\n3. TEST ESPORTAZIONE PER ARCHIVIO:');
    try {
      final archivi = await getDistinctArchivi();
      if (archivi.isNotEmpty) {
        final firstArchivio = archivi.first;
        print('   🔍 Test con archivio: "$firstArchivio"');
        final result = await exportArchiveToCsv(firstArchivio);
        print('   ✅ Archivio: ${result != null ? "OK" : "FAILED"}');
      } else {
        print('   ⚠️ Nessun archivio trovato');
      }
    } catch (e) {
      print('   ❌ Archivio: $e');
    }

    // 4. Statistiche database
    print('\n4. STATISTICHE DATABASE:');
    try {
      final countQuery = await _dbCatalogoAttivo!.rawQuery('SELECT COUNT(*) as count FROM spartiti');
      final total = countQuery.first['count'] as int? ?? 0;
      print('   📊 Record totali: $total');

      final volumeCountQuery = await _dbCatalogoAttivo!.rawQuery(
          "SELECT COUNT(*) as count FROM spartiti WHERE tipodocu = 'V'"
      );
      final volumeCount = volumeCountQuery.first['count'] as int? ?? 0;
      print('   📚 Record volume (V): $volumeCount');

      final braniCountQuery = await _dbCatalogoAttivo!.rawQuery(
          "SELECT COUNT(*) as count FROM spartiti WHERE tipodocu = 'brano'"
      );
      final braniCount = braniCountQuery.first['count'] as int? ?? 0;
      print('   🎵 Record brani: $braniCount');

      if (volumeCount + braniCount != total) {
        print('   ⚠️ ATTENZIONE: Somma non corrisponde! ($volumeCount + $braniCount ≠ $total)');
      }
    } catch (e) {
      print('   ❌ Statistiche: $e');
    }

    print('\n🧪 TEST COMPLETATO 🧪');
  }

  // ============================ METODI HELPER ============================

  Future<void> _verifyTableStructure(Database db) async {
    try {
      final tableInfo = await db.rawQuery("PRAGMA table_info('spartiti')");
      debugPrint('ðŸ—ï¸ Struttura tabella spartiti:');
      for (final column in tableInfo) {
        debugPrint('   ${column['name']} (${column['type']})');
      }
    } catch (e) {
      debugPrint('âš ï¸ Errore verifica struttura: $e');
    }
  }

  List<String> _parseCsvLine(String line, String separator) {
    final result = <String>[];
    final buffer = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < line.length; i++) {
      final char = line[i];

      if (char == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == separator && !inQuotes) {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }

    result.add(buffer.toString());
    return result;
  }

  Future<void> _disableTriggers(Database db) async {
    try {
      await db.execute('DROP TRIGGER IF EXISTS spartiti_ai');
      await db.execute('DROP TRIGGER IF EXISTS spartiti_au');
      await db.execute('DROP TRIGGER IF EXISTS spartiti_ad');
      debugPrint('ðŸ”§ Trigger disabilitati');
    } catch (e) {
      debugPrint('âš ï¸ Errore disabilitazione trigger: $e');
    }
  }

  Future<void> _enableTriggers(Database db) async {
    try {
      await _creaTriggerFTS(db);
      debugPrint('ðŸ”§ Trigger riattivati');
    } catch (e) {
      debugPrint('âš ï¸ Errore abilitazione trigger: $e');
    }
  }

  Future<void> _rebuildFTS(Database db) async {
    try {
      debugPrint('ðŸ”„ Ricostruzione indice FTS...');

      final countResult = await db.rawQuery('SELECT COUNT(*) as count FROM spartiti');
      final total = countResult.first['count'] as int? ?? 0;

      await db.execute('DELETE FROM spartiti_fts');

      debugPrint('   Ricostruendo $total record...');

      await db.rawQuery('''
      INSERT INTO spartiti_fts(rowid, titolo, autore, volume, ArchivioProvenienza)
      SELECT IdBra, titolo, autore, volume, ArchivioProvenienza 
      FROM spartiti
    ''');

      debugPrint('âœ… Indice FTS ricostruito ($total record)');

      return;

    } catch (e) {
      debugPrint('âŒ Errore ricostruzione FTS: $e');
      try {
        await db.execute('INSERT INTO spartiti_fts(spartiti_fts) VALUES(\'rebuild\')');
        debugPrint('âœ… Indice FTS ricostruito con comando REBUILD');
      } catch (e2) {
        debugPrint('âŒ Anche il REBUILD ha fallito: $e2');
      }
    }
  }

  Future<void> _updateCatalogCount(String dbName, int count) async {
    try {
      if (_dbGlobale != null) {
        final catalogo = await _dbGlobale!.query(
            'elenco_cataloghi',
            where: 'nome_file_db = ?',
            whereArgs: [dbName],
            limit: 1
        );

        if (catalogo.isNotEmpty) {
          await _dbGlobale!.update(
              'elenco_cataloghi',
              {
                'conteggio_brani': count,
                'data_ultimo_aggiornamento': DateTime.now().toIso8601String()
              },
              where: 'nome_file_db = ?',
              whereArgs: [dbName]
          );
          debugPrint('ðŸ“Š Conteggio catalogo aggiornato: $count brani');
        } else {
          debugPrint('âš ï¸ Catalogo non trovato: $dbName');
        }
      } else {
        debugPrint('âš ï¸ Database globale non disponibile');
      }
    } catch (e) {
      debugPrint('âŒ Errore aggiornamento conteggio catalogo: $e');
    }
  }

  String _sanitizeFileName(String name) {
    return name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .replaceAll(RegExp(r'\s+'), '_')
        .trim();
  }

  Future<List<String>> getDistinctVolumes() async {
    if (_dbCatalogoAttivo == null) return [];

    final results = await _dbCatalogoAttivo!.rawQuery(
        "SELECT DISTINCT volume FROM spartiti WHERE tipodocu = 'V' AND IdBra = IdVolume AND volume IS NOT NULL AND volume != '' ORDER BY volume"
    );
    return results.map((r) => r['volume'].toString()).toList();
  }

  Future<List<String>> getDistinctArchivi() async {
    if (_dbCatalogoAttivo == null) return [];

    final results = await _dbCatalogoAttivo!.rawQuery(
        "SELECT DISTINCT ArchivioProvenienza FROM spartiti WHERE ArchivioProvenienza IS NOT NULL AND ArchivioProvenienza != '' ORDER BY ArchivioProvenienza"
    );
    return results.map((r) => r['ArchivioProvenienza'].toString()).toList();
  }

  Future<List<String>> getDistinctAutori() async {
    if (_dbCatalogoAttivo == null) return [];

    final results = await _dbCatalogoAttivo!.rawQuery(
        "SELECT DISTINCT autore FROM spartiti WHERE autore IS NOT NULL AND autore != '' ORDER BY autore"
    );
    return results.map((r) => r['autore'].toString()).toList();
  }

  Future<List<String>> getDistinctStrumenti() async {
    if (_dbCatalogoAttivo == null) return [];

    final results = await _dbCatalogoAttivo!.rawQuery(
        "SELECT DISTINCT strumento FROM spartiti WHERE strumento IS NOT NULL AND strumento != '' ORDER BY strumento"
    );
    return results.map((r) => r['strumento'].toString()).toList();
  }

  Future<List<Map<String, dynamic>>> getVolumiWithIds() async {
    if (_dbCatalogoAttivo == null) return [];

    return await _dbCatalogoAttivo!.rawQuery(
        "SELECT DISTINCT IdVolume, volume FROM spartiti WHERE tipodocu = 'V' AND IdBra = IdVolume ORDER BY volume"
    );
  }

  bool get isDatabaseLoaded => _dbCatalogoAttivo != null;

  // ============================ METODI DIAGNOSTICI ============================

  Future<int> populateCatalogFromMaster(String targetDbName) async {
    debugPrint('ðŸ“š Popolazione catalogo $targetDbName da master');

    try {
      final masterPath = p.join(_databasePath, _vecchioDbName);
      final targetPath = p.join(_databasePath, targetDbName);

      if (!await File(masterPath).exists()) {
        debugPrint('âŒ Database master non trovato');
        return 0;
      }

      final masterDb = await openDatabase(masterPath, readOnly: true);
      final targetDb = await openDatabase(targetPath);

      final records = await masterDb.rawQuery('SELECT * FROM spartiti');
      int copiedCount = 0;

      await targetDb.transaction((txn) async {
        for (final record in records) {
          try {
            await txn.insert('spartiti', record);
            copiedCount++;
          } catch (_) {}
        }
      });

      await masterDb.close();
      await targetDb.close();

      debugPrint('âœ… Copiati $copiedCount record dal master');
      return copiedCount;

    } catch (e) {
      debugPrint('âŒ Errore popolazione da master: $e');
      return 0;
    }
  }

  Future<void> runDiagnostics() async {
    debugPrint('\nðŸ” DIAGNOSTICA DATABASE SERVICE ðŸ”');
    debugPrint('====================================\n');

    try {
      debugPrint('ðŸ“ Percorso database: $_databasePath');
      debugPrint('ðŸŽ¯ Catalogo attivo: $_activeCatalogDbName');

      if (_dbGlobale != null) {
        final cataloghi = await getAvailableVolumes();
        debugPrint('ðŸ“Š Cataloghi disponibili: ${cataloghi.length}');

        for (final cat in cataloghi) {
          debugPrint('  - ${cat['nome_catalogo']} (${cat['nome_file_db']}): ${cat['conteggio_brani']} brani');
        }
      }

      if (_dbCatalogoAttivo != null) {
        final ftsStatus = await getFTSStatus();
        debugPrint('\nðŸ” STATO FTS:');
        debugPrint('  - Spartiti: ${ftsStatus['spartiti_count']}');
        debugPrint('  - FTS: ${ftsStatus['fts_count']}');
        debugPrint('  - Sincronizzato: ${ftsStatus['synced']}');
        debugPrint('  - Messaggio: ${ftsStatus['message']}');

        debugPrint('\nðŸ§ª TEST RICERCA RAPIDO "a":');
        final testResults = await searchFTS('a');
        debugPrint('  - Risultati: ${testResults.length}');
      }

      debugPrint('\nâœ… Diagnostica completata\n');
    } catch (e) {
      debugPrint('âŒ Errore diagnostica: $e\n');
    }
  }

  Future<void> testSmallImport(String csvPath, String targetDbName, int maxRows) async {
    debugPrint('\nðŸ§ª TEST IMPORT PICCOLO (max $maxRows righe)');

    final tempDbName = 'test_${DateTime.now().millisecondsSinceEpoch}.db';
    await createCatalogoDatabase(tempDbName);

    final result = await importFromCsv(csvPath, tempDbName);

    debugPrint('ðŸ§ª Test completato: $result record importati');

    final tempPath = p.join(_databasePath, tempDbName);
    try {
      await File(tempPath).delete();
    } catch (_) {}
  }

  Future<void> cleanupOldCsvFiles({int maxAgeHours = 24}) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final now = DateTime.now();
      final cutoff = now.subtract(Duration(hours: maxAgeHours));

      final csvFiles = Directory(tempDir.path)
          .listSync()
          .where((file) =>
      file is File &&
          file.path.toLowerCase().endsWith('.csv') &&
          file.path.toLowerCase().contains('spartiti_export_'))
          .cast<File>()
          .toList();

      int deletedCount = 0;

      for (final file in csvFiles) {
        final stat = file.statSync();
        final modified = stat.modified;

        if (modified.isBefore(cutoff)) {
          await file.delete();
          deletedCount++;
        }
      }

      if (deletedCount > 0) {
        debugPrint('ðŸ§¹ Puliti $deletedCount file CSV vecchi (> $maxAgeHours ore)');
      }

    } catch (e) {
      debugPrint('âš ï¸ Errore pulizia file CSV: $e');
    }
  }
  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1048576) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1073741824) return '${(bytes / 1048576).toStringAsFixed(1)} MB';
    return '${(bytes / 1073741824).toStringAsFixed(1)} GB';
  }

  Future<void> cleanupTempFiles({
    int maxAgeDaysForCsv = 30,
    int maxAgeHoursForOthers = 24,
    bool keepCsvFiles = true,
  }) async {
    try {
      debugPrint('\n🧹 PULIZIA FILE TEMPORANEI');
      debugPrint('===========================');

      final tempDir = await getTemporaryDirectory();
      if (!await tempDir.exists()) return;

      final now = DateTime.now();
      final cutoffCsv = now.subtract(Duration(days: maxAgeDaysForCsv));
      final cutoffOthers = now.subtract(Duration(hours: maxAgeHoursForOthers));

      final entities = await tempDir.list().toList();
      final files = entities.whereType<File>().toList();

      int deletedCount = 0;
      int keptCount = 0;
      int deletedSize = 0;

      debugPrint('🔍 Analisi ${files.length} file...');

      for (final file in files) {
        try {
          final stat = await file.stat();
          final modified = stat.modified;
          final size = stat.size;
          final fileName = p.basename(file.path);
          final extension = fileName.toLowerCase().split('.').last;

          bool shouldDelete = false;
          String reason = '';

          // 1. Mantieni CSV se keepCsvFiles = true
          if (keepCsvFiles && extension == 'csv') {
            if (modified.isBefore(cutoffCsv)) {
              shouldDelete = true;
              reason = 'CSV troppo vecchio (> $maxAgeDaysForCsv giorni)';
            } else {
              keptCount++;
              continue;
            }
          }

          // 2. Mantieni TXT
          else if (extension == 'txt') {
            keptCount++;
            continue;
          }

          // 3. Elimina file vecchi
          else if (modified.isBefore(cutoffOthers)) {
            shouldDelete = true;
            reason = 'file troppo vecchio (> $maxAgeHoursForOthers ore)';
          }

          // 4. Elimina pattern specifici
          else if (fileName.startsWith('temp_') && fileName.endsWith('.db')) {
            shouldDelete = true;
            reason = 'database temporaneo';
          }
          else if (fileName.startsWith('test_') && fileName.endsWith('.db')) {
            shouldDelete = true;
            reason = 'database di test';
          }
          else if (fileName.endsWith('.tmp')) {
            shouldDelete = true;
            reason = 'file temporaneo .tmp';
          }
          else if (fileName.contains('flutter_')) {
            shouldDelete = true;
            reason = 'cache flutter';
          }
          else if (fileName.contains('sqflite_')) {
            shouldDelete = true;
            reason = 'cache sqflite';
          }

          if (shouldDelete) {
            try {
              await file.delete();
              deletedCount++;
              deletedSize += size;

              if (deletedCount <= 5) {
                debugPrint('   🗑️ Eliminato: $fileName - $reason');
              }
            } catch (e) {
              debugPrint('   ⚠️ Impossibile eliminare $fileName: $e');
            }
          } else {
            keptCount++;
          }

        } catch (e) {
          debugPrint('   ⚠️ Errore elaborazione file: $e');
        }
      }

      debugPrint('\n📊 REPORT PULIZIA:');
      debugPrint('   - File eliminati: $deletedCount');
      debugPrint('   - File mantenuti: $keptCount');
      debugPrint('   - Spazio liberato: ${_formatBytes(deletedSize)}');

    } catch (e) {
      debugPrint('❌ Errore pulizia file temporanei: $e');
      rethrow;
    }
  }

  Future<void> close() async {
    try {
      if (_dbCatalogoAttivo != null) {
        await _dbCatalogoAttivo!.close();
        _dbCatalogoAttivo = null;
      }
      if (_dbGlobale != null) {
        await _dbGlobale!.close();
        _dbGlobale = null;
      }
    } catch (_) {}
  }

  // ============================ METODI PER GESTIONE CATALOGHI ============================

  Future<bool> createNewCatalog(String nomeCatalogo, String nomeFileDb, String descrizione) async {
    try {
      if (_dbGlobale == null) return false;

      final ora = DateTime.now().toIso8601String();

      final id = await _dbGlobale!.insert('elenco_cataloghi', {
        'nome_catalogo': nomeCatalogo,
        'nome_file_db': nomeFileDb,
        'descrizione': descrizione,
        'data_creazione': ora,
        'data_ultimo_aggiornamento': ora,
        'conteggio_brani': 0,
        'icona_catalogo': 'default'
      });

      if (id > 0) {
        await createCatalogoDatabase(nomeFileDb);
        debugPrint('âœ… Catalogo creato: $nomeCatalogo ($nomeFileDb)');
        return true;
      }
    } catch (e) {
      debugPrint('âŒ Errore creazione catalogo: $e');
    }
    return false;
  }

  Future<bool> deleteCatalog(String dbName) async {
    try {
      if (_dbGlobale == null) return false;

      if (dbName == _activeCatalogDbName) {
        debugPrint('âš ï¸ Non puoi eliminare il catalogo attivo');
        return false;
      }

      final result = await _dbGlobale!.delete(
          'elenco_cataloghi',
          where: 'nome_file_db = ?',
          whereArgs: [dbName]
      );

      if (result > 0) {
        final dbPath = p.join(_databasePath, dbName);
        try {
          await File(dbPath).delete();
          debugPrint('ðŸ—‘ï¸ Catalogo eliminato: $dbName');
        } catch (_) {}
        return true;
      }
    } catch (e) {
      debugPrint('âŒ Errore eliminazione catalogo: $e');
    }
    return false;
  }

  Future<void> updateCatalogInfo(int id, Map<String, dynamic> updates) async {
    try {
      if (_dbGlobale != null) {
        updates['data_ultimo_aggiornamento'] = DateTime.now().toIso8601String();
        await _dbGlobale!.update(
            'elenco_cataloghi',
            updates,
            where: 'id = ?',
            whereArgs: [id]
        );
        debugPrint('ðŸ“ Catalogo aggiornato: ID $id');
      }
    } catch (e) {
      debugPrint('âŒ Errore aggiornamento catalogo: $e');
    }
  }

  Future<int> getRecordCount(String dbName) async {
    try {
      final dbPath = p.join(_databasePath, dbName);
      if (await File(dbPath).exists()) {
        final db = await openDatabase(dbPath, readOnly: true);
        final result = await db.rawQuery('SELECT COUNT(*) as count FROM spartiti');
        final count = result.first['count'] as int? ?? 0;
        await db.close();
        return count;
      }
    } catch (e) {
      debugPrint('âŒ Errore conteggio record: $e');
    }
    return 0;
  }

  // ============================ METODI IMPORT AVANZATI CSV ============================

  Future<Map<String, dynamic>> advancedCsvImport(
      String csvPath,
      String targetDbName,
      {
        required Map<String, String> columnMapping,
        bool deduplicate = true,
        bool createMissingVolumes = true,
        bool preserveExisting = true,
        String duplicateResolution = 'keep_latest',
        Function(int current, int total)? onProgress,
      }
      ) async {
    final stopwatch = Stopwatch()..start();

    try {
      debugPrint('\nðŸŽ¯ IMPORT AVANZATO CSV');
      debugPrint('======================');
      debugPrint('ðŸ“ File: $csvPath');
      debugPrint('ðŸ“Š Catalogo: $targetDbName');
      debugPrint('âš™ï¸ Opzioni: deduplica=$deduplicate, strategia=$duplicateResolution');

      final dbPath = p.join(_databasePath, targetDbName);
      final db = await openDatabase(dbPath);

      final preImportStats = await _getDatabaseStats(db);

      final importedCount = await _importFromCsvWithVolumeLogic(
        csvPath,
        db,
        columnMapping,
        createMissingVolumes: createMissingVolumes,
        preserveExisting: preserveExisting,
        onProgress: onProgress,
      );

      if (deduplicate) {
        await _deduplicateVolumes(db, strategy: duplicateResolution);
      }

      await _rebuildFTS(db);

      final postImportStats = await _getDatabaseStats(db);

// await db.close(); //  RIMOSSO - il database rimane in cache

      final duration = stopwatch.elapsedMilliseconds;

      await _updateCatalogCount(targetDbName, postImportStats['total_records'] ?? 0);

      debugPrint('\nðŸ“Š REPORT IMPORT COMPLETO');
      debugPrint('========================');
      debugPrint('â±ï¸ Durata: ${duration}ms');
      debugPrint('ðŸ“¥ Record importati: $importedCount');
      debugPrint('ðŸ“ˆ Record totali pre-import: ${preImportStats['total_records']}');
      debugPrint('ðŸ“ˆ Record totali post-import: ${postImportStats['total_records']}');
      debugPrint('ðŸ“š Volumi pre-import: ${preImportStats['volume_count']}');
      debugPrint('ðŸ“š Volumi post-import: ${postImportStats['volume_count']}');
      debugPrint('ðŸŽµ Brani pre-import: ${preImportStats['piece_count']}');
      debugPrint('ðŸŽµ Brani post-import: ${postImportStats['piece_count']}');

      return {
        'success': true,
        'imported_count': importedCount,
        'duration_ms': duration,
        'pre_import_stats': preImportStats,
        'post_import_stats': postImportStats,
        'message': 'Importazione completata con successo'
      };

    } catch (e, stackTrace) {
      debugPrint('âŒ ERRORE IMPORT AVANZATO: $e');
      debugPrint('Stack trace: $stackTrace');

      return {
        'success': false,
        'imported_count': 0,
        'error': e.toString(),
        'message': 'Importazione fallita'
      };
    }
  }

  Future<int> _importFromCsvWithVolumeLogic(
      String csvPath,
      Database db,
      Map<String, String> columnMapping,
      {
        bool createMissingVolumes = true,
        bool preserveExisting = true,
        Function(int current, int total)? onProgress,
      }
      ) async {
    debugPrint('ðŸ“¥ Lettura e parsing CSV...');

    final csvData = await _readAndParseCsv(csvPath);
    if (csvData.isEmpty) return 0;

    final Map<String, List<Map<String, dynamic>>> recordsByVolume = {};

    for (final record in csvData) {
      final volume = record[columnMapping['volume']]?.toString().trim() ?? '';
      if (volume.isNotEmpty) {
        if (!recordsByVolume.containsKey(volume)) {
          recordsByVolume[volume] = [];
        }
        recordsByVolume[volume]!.add(record);
      }
    }

    debugPrint('ðŸ“š Volumi trovati: ${recordsByVolume.keys.length}');

    int totalImported = 0;
    int currentRecord = 0;
    final totalRecords = csvData.length;

    await _disableTriggers(db);

    try {
      for (final volume in recordsByVolume.keys) {
        final volumeRecords = recordsByVolume[volume]!;

        volumeRecords.sort((a, b) {
          final tipoA = a[columnMapping['TipoDocu']]?.toString() ?? '';
          final tipoB = b[columnMapping['TipoDocu']]?.toString() ?? '';

          if (tipoA == 'V' && tipoB != 'V') return -1;
          if (tipoA != 'V' && tipoB == 'V') return 1;

          final numPagA = int.tryParse(a[columnMapping['NumPag']]?.toString() ?? '0') ?? 0;
          final numPagB = int.tryParse(b[columnMapping['NumPag']]?.toString() ?? '0') ?? 0;

          return numPagA.compareTo(numPagB);
        });

        final imported = await _importVolumeRecords(
          db,
          volume,
          volumeRecords,
          columnMapping,
          createMissingVolumes: createMissingVolumes,
          preserveExisting: preserveExisting,
        );

        totalImported += imported;
        currentRecord += volumeRecords.length;

        if (onProgress != null) {
          onProgress(currentRecord, totalRecords);
        }
      }

      await _enableTriggers(db);

      debugPrint('âœ… Importazione completata: $totalImported record');
      return totalImported;

    } catch (e) {
      await _enableTriggers(db);
      rethrow;
    }
  }

  Future<int> _importVolumeRecords(
      Database db,
      String volumeName,
      List<Map<String, dynamic>> records,
      Map<String, String> columnMapping,
      {
        bool createMissingVolumes = true,
        bool preserveExisting = true,
      }
      ) async {
    int importedCount = 0;
    int? volumeIdBra = null;
    int? currentVolumeId = null;

    debugPrint('ðŸ“– Importazione volume: "$volumeName" (${records.length} record)');

    try {
      for (int i = 0; i < records.length; i++) {
        final record = records[i];
        final tipoDocu = record[columnMapping['TipoDocu']]?.toString() ?? '';

        final dbRecord = <String, dynamic>{};

        for (final entry in columnMapping.entries) {
          final dbColumn = entry.key;
          final csvColumn = entry.value;

          if (csvColumn.isNotEmpty && record.containsKey(csvColumn)) {
            final value = record[csvColumn];

            if (dbColumn == 'NumPag' || dbColumn == 'NumOrig') {
              dbRecord[dbColumn] = int.tryParse(value?.toString() ?? '0') ?? 0;
            } else {
              dbRecord[dbColumn] = value?.toString() ?? '';
            }
          }
        }

        if (!dbRecord.containsKey('volume') || dbRecord['volume'] == null) {
          dbRecord['volume'] = volumeName;
        }

        if (tipoDocu == 'V') {
          if (preserveExisting) {
            final existingVolumes = await db.query(
                'spartiti',
                where: 'volume = ? AND TipoDocu = ? AND (IdBra = IdVolume OR IdVolume IS NULL)',
                whereArgs: [volumeName, 'V']
            );

            if (existingVolumes.isNotEmpty) {
              volumeIdBra = existingVolumes.first['IdBra'] as int?;
              currentVolumeId = volumeIdBra;
              debugPrint('   âš ï¸ Volume "$volumeName" giÃ  esistente (ID: $volumeIdBra)');
              continue;
            }
          }

          final insertedId = await db.insert('spartiti', dbRecord);
          volumeIdBra = insertedId;
          currentVolumeId = insertedId;

          await db.update(
              'spartiti',
              {'IdVolume': insertedId.toString()},
              where: 'IdBra = ?',
              whereArgs: [insertedId]
          );

          debugPrint('   âœ… Creato record volume (ID: $insertedId)');
          importedCount++;

        } else {
          if (currentVolumeId == null && createMissingVolumes) {
            final implicitVolumeId = await _createImplicitVolume(db, volumeName);
            currentVolumeId = implicitVolumeId;
            volumeIdBra = implicitVolumeId;
          }

          if (currentVolumeId != null) {
            dbRecord['IdVolume'] = currentVolumeId.toString();
          }

          if (preserveExisting) {
            final existingPieces = await db.query(
                'spartiti',
                where: 'titolo = ? AND volume = ? AND TipoDocu = ?',
                whereArgs: [dbRecord['titolo'], volumeName, 'brano']
            );

            if (existingPieces.isNotEmpty) {
              debugPrint('   âš ï¸ Brano "${dbRecord['titolo']}" giÃ  esiste, salto');
              continue;
            }
          }

          final insertedId = await db.insert('spartiti', dbRecord);
          importedCount++;
        }
      }

      debugPrint('   âœ… Volume "$volumeName": $importedCount record importati');
      return importedCount;

    } catch (e) {
      debugPrint('âŒ Errore importazione volume "$volumeName": $e');
      return 0;
    }
  }

  Future<int> _createImplicitVolume(Database db, String volumeName) async {
    debugPrint('   ðŸ“˜ Creazione volume implicito per: "$volumeName"');

    final volumeRecord = {
      'titolo': volumeName,
      'autore': '',
      'strumento': '',
      'volume': volumeName,
      'PercRadice': '',
      'PercResto': '',
      'PrimoLink': '',
      'TipoMulti': '',
      'TipoDocu': 'V',
      'ArchivioProvenienza': '',
      'NumPag': 0,
      'NumOrig': 0,
      'IdAutore': '',
    };

    final volumeId = await db.insert('spartiti', volumeRecord);

    await db.update(
        'spartiti',
        {'IdVolume': volumeId.toString()},
        where: 'IdBra = ?',
        whereArgs: [volumeId]
    );

    debugPrint('     Volume implicito creato (ID: $volumeId)');
    return volumeId;
  }

  Future<void> _deduplicateVolumes(Database db, {String strategy = 'keep_latest'}) async {
    debugPrint('ðŸ” Ricerca volumi duplicati con strategia: $strategy');

    final volumeRecords = await db.query(
        'spartiti',
        where: 'TipoDocu = ?',
        whereArgs: ['V']
    );

    final Map<String, List<Map<String, dynamic>>> volumesByName = {};

    for (final record in volumeRecords) {
      final volumeName = record['volume']?.toString() ?? '';
      if (volumeName.isNotEmpty) {
        if (!volumesByName.containsKey(volumeName)) {
          volumesByName[volumeName] = [];
        }
        volumesByName[volumeName]!.add(Map<String, dynamic>.from(record));
      }
    }

    int duplicatesFixed = 0;

    for (final entry in volumesByName.entries) {
      final volumeName = entry.key;
      final volumes = entry.value;

      if (volumes.length > 1) {
        debugPrint('âš ï¸ Volume duplicato: "$volumeName" (${volumes.length} occorrenze)');

        int mainVolumeIndex = 0;

        if (strategy == 'keep_latest') {
          volumes.sort((a, b) {
            final aId = a['IdBra'] as int? ?? 0;
            final bId = b['IdBra'] as int? ?? 0;
            return bId.compareTo(aId);
          });
          mainVolumeIndex = 0;

        } else if (strategy == 'keep_most_complete') {
          volumes.sort((a, b) {
            final aScore = _calculateRecordCompleteness(a);
            final bScore = _calculateRecordCompleteness(b);
            return bScore.compareTo(aScore);
          });
          mainVolumeIndex = 0;

        } else if (strategy == 'merge') {
          volumes.sort((a, b) {
            final aScore = _calculateRecordCompleteness(a);
            final bScore = _calculateRecordCompleteness(b);
            if (aScore != bScore) return bScore.compareTo(aScore);

            final aId = a['IdBra'] as int? ?? 0;
            final bId = b['IdBra'] as int? ?? 0;
            return bId.compareTo(aId);
          });
          mainVolumeIndex = 0;
        }

        final mainVolume = volumes[mainVolumeIndex];
        final mainVolumeId = mainVolume['IdBra'] as int?;

        if (mainVolumeId == null) continue;

        debugPrint('   âœ… Volume principale selezionato (ID $mainVolumeId)');

        for (int i = 0; i < volumes.length; i++) {
          if (i == mainVolumeIndex) continue;

          final duplicate = volumes[i];
          final duplicateId = duplicate['IdBra'] as int?;

          if (duplicateId == null) continue;

          await db.update(
              'spartiti',
              {'IdVolume': mainVolumeId.toString()},
              where: 'IdVolume = ? AND IdBra != IdVolume',
              whereArgs: [duplicateId.toString()]
          );

          if (strategy == 'merge') {
            await _mergeVolumeData(db, mainVolumeId, duplicate);
          }

          await db.delete(
              'spartiti',
              where: 'IdBra = ?',
              whereArgs: [duplicateId]
          );

          duplicatesFixed++;
        }
      }
    }

    debugPrint(duplicatesFixed > 0
        ? 'âœ… Risolti $duplicatesFixed duplicati volume'
        : 'âœ… Nessun duplicato trovato');
  }

  int _calculateRecordCompleteness(Map<String, dynamic> record) {
    int score = 0;

    final importantFields = ['titolo', 'autore', 'strumento', 'ArchivioProvenienza', 'PercResto'];

    for (final field in importantFields) {
      final value = record[field]?.toString() ?? '';
      if (value.trim().isNotEmpty) {
        score += 10;
      }
    }

    final numPag = int.tryParse(record['NumPag']?.toString() ?? '0') ?? 0;
    if (numPag > 0) score += 5;

    if ((record['PrimoLink']?.toString() ?? '').isNotEmpty) score += 5;

    return score;
  }

  Future<void> _mergeVolumeData(Database db, int mainVolumeId, Map<String, dynamic> duplicate) async {
    try {
      final mainVolume = await db.query(
          'spartiti',
          where: 'IdBra = ?',
          whereArgs: [mainVolumeId],
          limit: 1
      );

      if (mainVolume.isEmpty) return;

      final main = mainVolume.first;
      final updates = <String, dynamic>{};

      final fieldsToCheck = [
        'autore', 'strumento', 'ArchivioProvenienza', 'PercRadice',
        'PrimoLink', 'TipoMulti', 'NumOrig', 'IdAutore'
      ];

      for (final field in fieldsToCheck) {
        final mainValue = main[field]?.toString() ?? '';
        final dupValue = duplicate[field]?.toString() ?? '';

        if (mainValue.isEmpty && dupValue.isNotEmpty) {
          updates[field] = dupValue;
          debugPrint('      ðŸ“ Copiato $field: "$dupValue"');
        }
      }

      final mainNumPag = int.tryParse(main['NumPag']?.toString() ?? '0') ?? 0;
      final dupNumPag = int.tryParse(duplicate['NumPag']?.toString() ?? '0') ?? 0;

      if (dupNumPag > mainNumPag) {
        updates['NumPag'] = dupNumPag;
        debugPrint('      ðŸ“ Aggiornato NumPag: $dupNumPag (era $mainNumPag)');
      }

      if (updates.isNotEmpty) {
        await db.update(
            'spartiti',
            updates,
            where: 'IdBra = ?',
            whereArgs: [mainVolumeId]
        );
        debugPrint('      âœ… Dati uniti nel volume principale');
      }
    } catch (e) {
      debugPrint('âš ï¸ Errore unione dati volume: $e');
    }
  }

  Future<Map<String, dynamic>> _getDatabaseStats(Database db) async {
    final totalResult = await db.rawQuery('SELECT COUNT(*) as count FROM spartiti');
    final volumeResult = await db.rawQuery(
        'SELECT COUNT(*) as count FROM spartiti WHERE TipoDocu = ?',
        ['V']
    );
    final pieceResult = await db.rawQuery(
        'SELECT COUNT(*) as count FROM spartiti WHERE TipoDocu = ?',
        ['brano']
    );

    return {
      'total_records': totalResult.first['count'] as int? ?? 0,
      'volume_count': volumeResult.first['count'] as int? ?? 0,
      'piece_count': pieceResult.first['count'] as int? ?? 0,
    };
  }

  Future<List<Map<String, dynamic>>> _readAndParseCsv(String csvPath) async {
    final file = File(csvPath);
    if (!await file.exists()) {
      throw Exception('File CSV non trovato');
    }

    String csvContent;
    try {
      csvContent = await file.readAsString(encoding: utf8);
    } catch (_) {
      csvContent = await file.readAsString(encoding: latin1);
    }

    if (csvContent.startsWith('\uFEFF')) {
      csvContent = csvContent.substring(1);
    }

    final lines = csvContent
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      return [];
    }

    final firstLine = lines[0];
    final separator = firstLine.contains(';') ? ';' : ',';

    final headers = _parseCsvLine(firstLine, separator)
        .map((h) => h.trim().replaceAll('"', ''))
        .toList();

    debugPrint('ðŸ“‹ Colonne CSV: ${headers.length}');

    final List<Map<String, dynamic>> records = [];

    for (int i = 1; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      try {
        final values = _parseCsvLine(line, separator)
            .map((v) => v.trim().replaceAll('"', ''))
            .toList();

        if (values.length >= headers.length) {
          final record = <String, dynamic>{};
          for (int j = 0; j < headers.length; j++) {
            record[headers[j]] = values[j];
          }
          records.add(record);
        }
      } catch (e) {
        debugPrint('âš ï¸ Errore parsing riga $i: $e');
      }
    }

    debugPrint('ðŸ“„ Righe CSV lette: ${records.length}');
    return records;
  }
}
