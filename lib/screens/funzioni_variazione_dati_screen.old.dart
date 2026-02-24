// lib/screens/funzioni_variazione_dati_screen.dart
// VERSIONE CON PERCORSO CORRETTO

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:livescore/main.dart';
import 'package:livescore/screens/widgets/pdf_viewer_sf_widget.dart';
import 'dart:io' show Platform;

class FunzioniVariazioneDatiScreen extends StatefulWidget {
  const FunzioniVariazioneDatiScreen({super.key});

  @override
  State<FunzioniVariazioneDatiScreen> createState() => _FunzioniVariazioneDatiScreenState();
}

class _FunzioniVariazioneDatiScreenState extends State<FunzioniVariazioneDatiScreen>
    with AutomaticKeepAliveClientMixin {
  bool _isQueryRunning = false;
  String? _error;
  List<Map<String, dynamic>> _queryResults = [];

  Duration? _dbQueryTime;

  late final TextEditingController _ricercaController;
  late final TextEditingController _strumentoController;
  late final TextEditingController _volumeController;
  late final TextEditingController _provenienzaController;
  late final TextEditingController _tipoMultiController;
  late final TextEditingController _autoreController;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _ricercaController = TextEditingController();
    _strumentoController = TextEditingController();
    _volumeController = TextEditingController();
    _provenienzaController = TextEditingController();
    _tipoMultiController = TextEditingController();
    _autoreController = TextEditingController();
    databaseService.addListener(_onDbChange);
  }

  @override
  void dispose() {
    databaseService.removeListener(_onDbChange);
    _ricercaController.dispose();
    _strumentoController.dispose();
    _volumeController.dispose();
    _provenienzaController.dispose();
    _tipoMultiController.dispose();
    _autoreController.dispose();
    super.dispose();
  }

  void _onDbChange() { if (mounted) setState(() {}); }

  String _processSimpleSearchTerms(String searchText) {
    final text = searchText.trim();
    if (text.isEmpty) return '';

    final cleanedText = text.replaceAll("'", " ").replaceAll("’", " ").replaceAll("`", " ");
    final words = cleanedText.split(' ').where((w) => w.isNotEmpty).map((w) => w.trim()).toList();

    final processed = words.map((w) {
      final cleanWord = w.replaceAll(RegExp(r'[.,;:!?]$'), '');
      if (cleanWord.length >= 3 && !cleanWord.endsWith('*')) {
        return '$cleanWord*';
      }
      return cleanWord;
    }).toList();

    if (processed.isEmpty) return '';

    final titleQuery = processed.map((w) => 'titolo:$w').join(' AND ');
    final authorQuery = processed.map((w) => 'autore:$w').join(' AND ');

    return '($titleQuery) OR ($authorQuery)';
  }

  Future<void> _executeQuery() async {
    if (databaseService.dbCatalogoAttivo == null) return;
    if (_isQueryRunning) return;

    setState(() { _isQueryRunning = true; _error = null; });

    try {
      final whereClauses = <String>[];
      final whereArgs = <dynamic>[];

      if (_ricercaController.text.isNotEmpty) {
        final searchText = _ricercaController.text.trim();
        final ftsOperators = [' OR ', ' AND ', ' NOT ', ' NEAR(', '*', '"', '(', ')', '-', ':'];
        final isAdvanced = ftsOperators.any((op) => searchText.toUpperCase().contains(op));

        String match;
        if (isAdvanced) {
          match = searchText;
        } else {
          match = _processSimpleSearchTerms(searchText);
          if (match.isEmpty) {
            match = '(titolo:$searchText*) OR (autore:$searchText*)';
          }
        }

        whereClauses.add('a.IdBra IN (SELECT rowid FROM spartiti_fts WHERE spartiti_fts MATCH ?)');
        whereArgs.add(match);
      }

      if (_autoreController.text.isNotEmpty) { whereClauses.add('a.autore LIKE ?'); whereArgs.add('%${_autoreController.text}%'); }
      if (_tipoMultiController.text.isNotEmpty) { whereClauses.add('a.TipoMulti LIKE ?'); whereArgs.add('%${_tipoMultiController.text}%'); }
      if (_volumeController.text.isNotEmpty) { whereClauses.add('a.volume LIKE ?'); whereArgs.add('%${_volumeController.text}%'); }
      if (_provenienzaController.text.isNotEmpty) { whereClauses.add('a.ArchivioProvenienza LIKE ?'); whereArgs.add('%${_provenienzaController.text}%'); }
      if (_strumentoController.text.isNotEmpty) { whereClauses.add('a.strumento LIKE ?'); whereArgs.add('%${_strumentoController.text}%'); }

      String where = whereClauses.isNotEmpty ? 'WHERE ${whereClauses.join(' AND ')}' : '';
      final sql = "SELECT DISTINCT a.* FROM spartiti a $where ORDER BY a.titolo COLLATE NOCASE, a.strumento LIMIT 200";

      final dbStopwatch = Stopwatch()..start();
      final results = await databaseService.dbCatalogoAttivo!.rawQuery(sql, whereArgs);
      dbStopwatch.stop();

      if (mounted) {
        setState(() {
          _queryResults = results;
          _isQueryRunning = false;
          _dbQueryTime = dbStopwatch.elapsed;
        });
      }
    } catch (e) {
      debugPrint('❌ ERRORE QUERY: $e');
      if (mounted) setState(() { _error = e.toString(); _isQueryRunning = false; });
    }
  }

  // 🔴 FUNZIONE CORRETTA CON PERCORSO FISSO
  Future<void> _openPdfFromRow(Map<String, dynamic> row) async {
    print('\n🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴');
    print('🔴 APERTURA PDF CON SF WIDGET');
    print('🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴🔴\n');

    final percResto = row['PercResto']?.toString() ?? '';
    final volume = row['volume']?.toString() ?? '';
    final page = int.tryParse(row['NumPag']?.toString() ?? '1') ?? 1;

    print('📌 percResto originale: "$percResto"');
    print('📌 volume: "$volume"');
    print('📌 page: $page');

    // 🔴 COSTRUZIONE PERCORSO CORRETTA
    String fullPath;

    // Base path di Android
    const String basePath = '/storage/emulated/0';

    // Pulisci percResto (togli / iniziale se presente)
    String cleanResto = percResto;
    if (cleanResto.startsWith('/')) {
      cleanResto = cleanResto.substring(1);
    }

    // Costruisci il percorso
    fullPath = '$basePath/$cleanResto/$volume';

    // Pulisci eventuali doppi slash
    fullPath = fullPath.replaceAll('//', '/');

    print('📌 fullPath costruito: "$fullPath"');

    // Verifica esistenza file
    final file = File(fullPath);
    final exists = await file.exists();
    print('📌 File esiste: $exists');

    if (!exists) {
      print('❌ FILE NON TROVATO!');

      // Prova a vedere se il file esiste in altre posizioni comuni
      final alternativePaths = [
        '/storage/emulated/0/$volume',
        '/storage/emulated/0/JamsetPDF/$volume',
        '/storage/emulated/0/Download/$volume',
      ];

      for (final altPath in alternativePaths) {
        print('📌 Provo: $altPath');
        final altFile = File(altPath);
        if (await altFile.exists()) {
          fullPath = altPath;
          print('✅ TROVATO in: $altPath');
          break;
        }
      }

      // Se ancora non trovato, mostra errore
      final fileExists = await File(fullPath).exists();
      if (!fileExists) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('File non trovato:\n$fullPath'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
        return;
      }
    }

    // Ottieni dimensioni
    try {
      final length = await file.length();
      print('📌 Dimensione: ${(length / 1024 / 1024).toStringAsFixed(1)} MB');
    } catch (e) {
      print('📌 Errore dimensione: $e');
    }

    // 🔴 APRI CON SF WIDGET
    print('🚀 APERTURA SF WIDGET...');

    if (mounted) {
      try {
        await Navigator.of(context).push(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (context) {
              print('✅ CREAZIONE WIDGET SF');
              return Scaffold(
                body: PdfViewerSfWidget(
                  pdfPath: fullPath,
                  title: '${row['titolo']} - ${row['autore']}',
                  initialPage: page,
                  backgroundColor: Colors.black,
                  onClosePressed: () {
                    print('🔴 CHIUSURA SF WIDGET');
                    Navigator.of(context).pop();
                  },
                ),
              );
            },
          ),
        );
        print('✅ NAVIGAZIONE COMPLETATA');
      } catch (e, stack) {
        print('❌ ERRORE APERTURA SF: $e');
        print('📌 STACK: $stack');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Errore apertura PDF: $e'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final String nomeCatalogo = databaseService.activeCatalogDbName.isEmpty
        ? "VecchioDb.db"
        : databaseService.activeCatalogDbName;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.indigo[900],
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ricerca Database', style: TextStyle(fontSize: 16)),
            Text('Catalogo: $nomeCatalogo', style: const TextStyle(fontSize: 11, color: Colors.yellowAccent)),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.all(8.0),
            child: Row(
              children: [
                Icon(Icons.visibility, size: 16, color: Colors.green),
                SizedBox(width: 4),
                Text('SF MODE', style: TextStyle(fontSize: 10, color: Colors.green)),
              ],
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            TextField(
              controller: _ricercaController,
              decoration: const InputDecoration(
                hintText: 'Cerca brano o autore...',
                border: OutlineInputBorder(),
                isDense: true,
                suffixIcon: Icon(Icons.search),
              ),
              onSubmitted: (_) => _executeQuery(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton.icon(onPressed: _executeQuery, icon: const Icon(Icons.search), label: const Text('CERCA')),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () => setState(() => _queryResults = []), child: const Text('PULISCI')),
                const SizedBox(width: 8),
                OutlinedButton.icon(onPressed: () => _showFiltersModal(context), icon: const Icon(Icons.filter_alt), label: const Text('FILTRI')),
                const Spacer(),
                if (_queryResults.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_queryResults.length} brani',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12),
                    ),
                  ),
              ],
            ),
            const Divider(),
            Expanded(child: _buildResultsSection()),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsSection() {
    if (_isQueryRunning) return const Center(child: CircularProgressIndicator());
    if (_queryResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/images/SherlockCerca2.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Nessun risultato trovato',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Prova con una ricerca diversa',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _queryResults.length,
      itemBuilder: (context, index) {
        final row = _queryResults[index];
        final titolo = row['titolo'] as String? ?? '';
        bool showHeader = index == 0 || (titolo.toUpperCase() != _queryResults[index-1]['titolo'].toString().toUpperCase());

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHeader)
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  color: Colors.indigo[800],
                  child: Text(
                    titolo.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  )
              ),
            InkWell(
              onTap: () => _openPdfFromRow(row),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: Colors.grey.shade200, width: 0.5)),
                  color: index.isEven ? Colors.white : Colors.grey.shade50,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: RichText(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        text: TextSpan(
                          style: const TextStyle(fontSize: 13, color: Colors.black87),
                          children: [
                            TextSpan(
                                text: row['strumento'] ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue,
                                  fontSize: 13,
                                )
                            ),
                            TextSpan(
                                text: ' - ',
                                style: const TextStyle(fontSize: 11)
                            ),
                            TextSpan(
                                text: row['autore'] ?? '',
                                style: const TextStyle(
                                  fontStyle: FontStyle.italic,
                                  fontSize: 11,
                                )
                            ),
                            TextSpan(
                                text: ' Pag: ',
                                style: const TextStyle(fontSize: 11)
                            ),
                            TextSpan(
                                text: row['NumPag']?.toString() ?? '',
                                style: const TextStyle(
                                  color: Colors.teal,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                )
                            ),
                            TextSpan(
                                text: ' Vol: ',
                                style: const TextStyle(fontSize: 11)
                            ),
                            TextSpan(
                                text: row['volume'] ?? '',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                )
                            ),
                            if (row['ArchivioProvenienza'] != null && row['ArchivioProvenienza'].toString().isNotEmpty)
                              TextSpan(
                                  text: ' Arch: ${row['ArchivioProvenienza']}',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 10,
                                  )
                              ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(Icons.picture_as_pdf, size: 12, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showFiltersModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Filtri Avanzati', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 16),
            TextField(controller: _autoreController, decoration: const InputDecoration(labelText: 'Autore')),
            TextField(controller: _strumentoController, decoration: const InputDecoration(labelText: 'Strumento')),
            TextField(controller: _volumeController, decoration: const InputDecoration(labelText: 'Volume')),
            TextField(controller: _provenienzaController, decoration: const InputDecoration(labelText: 'Archivio')),
            TextField(controller: _tipoMultiController, decoration: const InputDecoration(labelText: 'Tipo Multimedia')),
            const SizedBox(height: 24),
            ElevatedButton(onPressed: () { Navigator.pop(context); _executeQuery(); }, child: const Text('APPLICA FILTRI')),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}