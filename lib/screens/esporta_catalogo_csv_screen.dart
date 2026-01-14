// lib/screens/esporta_catalogo_csv_screen.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../services/database_service.dart';

class EsportaCatalogoCsvScreen extends StatefulWidget {
  const EsportaCatalogoCsvScreen({super.key});

  @override
  State<EsportaCatalogoCsvScreen> createState() => _EsportaCatalogoCsvScreenState();
}

class _EsportaCatalogoCsvScreenState extends State<EsportaCatalogoCsvScreen> {
  final DatabaseService databaseService = DatabaseService();

  String _exportType = 'completo';
  String _status = 'Pronto';
  double _progress = 0.0;
  bool _isProcessing = false;
  String? _generatedFilePath;
  int _exportedRecords = 0;

  final TextEditingController _fileNameController = TextEditingController();
  final TextEditingController _volumeTextController = TextEditingController();
  final TextEditingController _CollezioneTextController = TextEditingController();
  final TextEditingController _autoreTextController = TextEditingController();
  final TextEditingController _strumentoTextController = TextEditingController();

  // Supporto per selezioni multiple
  List<String> _selectedVolumes = [];
  List<String> _selectedCollezioni = [];
  List<String> _selectedAutori = [];
  List<String> _selectedStrumenti = [];

  List<String> _consoleOutput = [];
  final ScrollController _consoleScrollController = ScrollController();

  final List<Map<String, dynamic>> _exportOptions = [
    {'value': 'completo', 'label': 'Catalogo completo'},
    {'value': 'Collezione', 'label': 'Per Collezione'},
    {'value': 'volume', 'label': 'Per volume'},
    {'value': 'autore', 'label': 'Per autore'},
    {'value': 'strumento', 'label': 'Per strumento'},
  ];

  List<String> _volumes = [];
  List<String> _archivi = [];
  List<String> _autori = [];
  List<String> _strumenti = [];

  // CORREZIONE: Usa controllers separati per la ricerca
  final TextEditingController _searchVolumeController = TextEditingController();
  final TextEditingController _searchArchivioController = TextEditingController();
  final TextEditingController _searchAutoreController = TextEditingController();
  final TextEditingController _searchStrumentoController = TextEditingController();

  List<String> _filteredArchivi = [];
  List<String> _filteredVolumes = [];
  List<String> _filteredAutori = [];
  List<String> _filteredStrumenti = [];

  // Stato per comprimere/espandere le liste
  bool _expandedVolumes = false;
  bool _expandedArchivi = false;
  bool _expandedAutori = false;
  bool _expandedStrumenti = false;

  @override
  void initState() {
    super.initState();
    _generateDefaultFileName();
    _loadCatalogData();
  }

  @override
  void dispose() {
    // Pulizia dei controllers
    _searchVolumeController.dispose();
    _searchArchivioController.dispose();
    _searchAutoreController.dispose();
    _searchStrumentoController.dispose();
    super.dispose();
  }

  String _generateDefaultFileName() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    String fileName = '';

    switch (_exportType) {
      case 'completo':
        fileName = 'catalogo_completo_$timestamp.csv';
        break;
      case 'volume':
        if (_selectedVolumes.isNotEmpty) {
          final names = _selectedVolumes.take(3).map(_sanitizeFileName).join('_');
          fileName = 'volumi_${names}_$timestamp.csv';
        } else if (_volumeTextController.text.isNotEmpty) {
          fileName = 'volume_${_sanitizeFileName(_volumeTextController.text)}_$timestamp.csv';
        } else {
          fileName = 'volume_$timestamp.csv';
        }
        break;
      case 'Collezione':
        if (_selectedCollezioni.isNotEmpty) {
          final names = _selectedCollezioni.take(3).map(_sanitizeFileName).join('_');
          fileName = 'collezioni_${names}_$timestamp.csv';
        } else if (_CollezioneTextController.text.isNotEmpty) {
          fileName = 'collezione_${_sanitizeFileName(_CollezioneTextController.text)}_$timestamp.csv';
        } else {
          fileName = 'collezione_$timestamp.csv';
        }
        break;
      case 'autore':
        if (_selectedAutori.isNotEmpty) {
          final names = _selectedAutori.take(3).map(_sanitizeFileName).join('_');
          fileName = 'autori_${names}_$timestamp.csv';
        } else if (_autoreTextController.text.isNotEmpty) {
          fileName = 'autore_${_sanitizeFileName(_autoreTextController.text)}_$timestamp.csv';
        } else {
          fileName = 'autore_$timestamp.csv';
        }
        break;
      case 'strumento':
        if (_selectedStrumenti.isNotEmpty) {
          final names = _selectedStrumenti.take(3).map(_sanitizeFileName).join('_');
          fileName = 'strumenti_${names}_$timestamp.csv';
        } else if (_strumentoTextController.text.isNotEmpty) {
          fileName = 'strumento_${_sanitizeFileName(_strumentoTextController.text)}_$timestamp.csv';
        } else {
          fileName = 'strumento_$timestamp.csv';
        }
        break;
      default:
        fileName = 'esportazione_$timestamp.csv';
    }

    return fileName;
  }

  void _updateFileName() {
    final fileName = _generateDefaultFileName();
    _fileNameController.text = fileName;
  }

  Future<void> _loadCatalogData() async {
    try {
      _addConsoleOutput('🔍 Caricamento dati dal catalogo attivo...');

      await databaseService.initialize();

      _volumes = await databaseService.getDistinctVolumes();
      _archivi = await databaseService.getDistinctArchivi();
      _autori = await databaseService.getDistinctAutori();
      _strumenti = await databaseService.getDistinctStrumenti();

      _filteredArchivi = List.from(_archivi);
      _filteredVolumes = List.from(_volumes);
      _filteredAutori = List.from(_autori);
      _filteredStrumenti = List.from(_strumenti);

      _addConsoleOutput('✅ Dati caricati:');
      _addConsoleOutput('   • Volumi: ${_volumes.length}');
      _addConsoleOutput('   • Archivi/Collezioni: ${_archivi.length}');
      _addConsoleOutput('   • Autori: ${_autori.length}');
      _addConsoleOutput('   • Strumenti: ${_strumenti.length}');

      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      _addConsoleOutput('❌ Errore caricamento dati: $e');
    }
  }

  void _addConsoleOutput(String message) {
    final timestamp = DateTime.now().toString().split(' ')[1].substring(0, 12);
    _consoleOutput.add('[$timestamp] $message');

    if (_consoleOutput.length > 100) {
      _consoleOutput.removeAt(0);
    }

    if (mounted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _consoleScrollController.animateTo(
          _consoleScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  String _sanitizeFileName(String fileName) {
    final invalidChars = RegExp(r'[<>:"/\\|?*]');
    fileName = fileName.replaceAll(invalidChars, '_').replaceAll(RegExp(r'\s+'), '_').trim();
    fileName = fileName.replaceAll(RegExp(r'_+'), '_');
    fileName = fileName.replaceAll(RegExp(r'^_+|_+$'), '');
    if (fileName.length > 100) {
      fileName = '${fileName.substring(0, 97)}...';
    }
    return fileName;
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
    _addConsoleOutput('❌ $message');
  }

  Future<bool> _confirmFileName() async {
    final generatedName = _generateDefaultFileName();

    if (_fileNameController.text != generatedName && _fileNameController.text.isNotEmpty) {
      _addConsoleOutput('ℹ️ Usando nome file personalizzato dall\'utente');
      return true;
    }

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Conferma nome file'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nome file generato automaticamente:'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                generatedName,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Vuoi usare questo nome o modificarlo?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Modifica'),
          ),
          TextButton(
            onPressed: () {
              _fileNameController.text = generatedName;
              Navigator.pop(context, true);
            },
            child: const Text('Usa automatico'),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  Future<void> _exportToCsv() async {
    if (_isProcessing) return;

    // Validazione in base al tipo di esportazione
    if (_exportType == 'volume') {
      if (_selectedVolumes.isEmpty && _volumeTextController.text.isEmpty) {
        _showError('Seleziona almeno un volume o inseriscine uno manualmente');
        return;
      }
    } else if (_exportType == 'Collezione') {
      if (_selectedCollezioni.isEmpty && _CollezioneTextController.text.isEmpty) {
        _showError('Seleziona almeno una collezione o inseriscine una manualmente');
        return;
      }
    } else if (_exportType == 'autore') {
      if (_selectedAutori.isEmpty && _autoreTextController.text.isEmpty) {
        _showError('Seleziona almeno un autore o inseriscine uno manualmente');
        return;
      }
    } else if (_exportType == 'strumento') {
      if (_selectedStrumenti.isEmpty && _strumentoTextController.text.isEmpty) {
        _showError('Seleziona almeno uno strumento o inseriscine uno manualmente');
        return;
      }
    }

    final confirmed = await _confirmFileName();
    if (!confirmed) {
      _addConsoleOutput('⏸️ Esportazione annullata dall\'utente');
      return;
    }

    String fileName = _fileNameController.text.trim();
    if (fileName.isEmpty) {
      _showError('Nome file non valido');
      return;
    }

    fileName = _sanitizeFileName(fileName);
    if (fileName.isEmpty) {
      _showError('Nome file non valido');
      return;
    }

    if (!fileName.toLowerCase().endsWith('.csv')) {
      fileName = '$fileName.csv';
      _fileNameController.text = fileName;
    }

    setState(() {
      _isProcessing = true;
      _status = 'Preparazione esportazione...';
      _progress = 0.0;
      _generatedFilePath = null;
      _exportedRecords = 0;
    });

    _addConsoleOutput('\n══════════════════════════════════════════════════');
    _addConsoleOutput('🚀 INIZIO ESPORTAZIONE CSV');
    _addConsoleOutput('📊 Tipo: ${_exportOptions.firstWhere((opt) => opt['value'] == _exportType)['label']}');
    _addConsoleOutput('📁 Catalogo: ${databaseService.activeCatalogDbName}');

    try {
      String? csvPath;
      final startTime = DateTime.now();

      // Per esportazioni multiple, unisco i file
      if (_exportType == 'volume' && _selectedVolumes.length > 1) {
        _addConsoleOutput('📚 Avvio esportazione per ${_selectedVolumes.length} volumi');
        csvPath = await _exportMultipleVolumes(_selectedVolumes);
      } else if (_exportType == 'Collezione' && _selectedCollezioni.length > 1) {
        _addConsoleOutput('🏛️ Avvio esportazione per ${_selectedCollezioni.length} collezioni');
        csvPath = await _exportMultipleArchivi(_selectedCollezioni);
      } else {
        // Export singolo
        String? filterValue;

        switch (_exportType) {
          case 'volume':
            filterValue = _selectedVolumes.isNotEmpty
                ? _selectedVolumes.first
                : _volumeTextController.text;
            _addConsoleOutput('📚 Avvio esportazione per volume: "$filterValue"');
            csvPath = await databaseService.exportVolumeToCsv(filterValue!);
            break;

          case 'Collezione':
            filterValue = _selectedCollezioni.isNotEmpty
                ? _selectedCollezioni.first
                : _CollezioneTextController.text;
            _addConsoleOutput('🏛️ Avvio esportazione per collezione: "$filterValue"');
            csvPath = await databaseService.exportArchiveToCsv(filterValue!);
            break;

          case 'autore':
            filterValue = _selectedAutori.isNotEmpty
                ? _selectedAutori.first
                : _autoreTextController.text;
            _addConsoleOutput('👤 Avvio esportazione per autore: "$filterValue"');
            csvPath = await databaseService.exportAuthorToCsv(filterValue!);
            break;

          case 'strumento':
            filterValue = _selectedStrumenti.isNotEmpty
                ? _selectedStrumenti.first
                : _strumentoTextController.text;
            _addConsoleOutput('🎵 Avvio esportazione per strumento: "$filterValue"');
            csvPath = await databaseService.exportInstrumentToCsv(filterValue!);
            break;

          case 'completo':
            _addConsoleOutput('📦 Avvio esportazione catalogo completo');
            csvPath = await databaseService.exportFullCatalogToCsv();
            break;
        }
      }

      if (csvPath == null) {
        throw Exception('Il DatabaseService ha restituito null');
      }

      final file = File(csvPath);
      final stats = file.statSync();
      final lines = await file.readAsLines();
      final recordCount = lines.length - 1;

      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      _addConsoleOutput('✅ File generato');
      _addConsoleOutput('📁 Percorso: $csvPath');
      _addConsoleOutput('💾 Dimensione: ${stats.size} bytes');
      _addConsoleOutput('📊 Record esportati: $recordCount');
      _addConsoleOutput('⏱️ Durata totale: ${duration.inSeconds} secondi');

      _updateProgress('✅ Esportazione completata!', 1.0);

      if (mounted) {
        setState(() {
          _generatedFilePath = csvPath;
          _exportedRecords = recordCount;
          _isProcessing = false;
        });
      }

      await _saveExportLog(csvPath, recordCount, duration);

    } catch (e, stackTrace) {
      _addConsoleOutput('❌ ERRORE ESPORTAZIONE: $e');
      if (stackTrace != null) {
        _addConsoleOutput('🔍 Stack trace: $stackTrace');
      }

      _updateProgress('❌ Errore: $e', 0.0);

      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<String?> _exportMultipleVolumes(List<String> volumes) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'volumi_multipli_$timestamp.csv';
      final finalPath = '${tempDir.path}/$fileName';

      final sink = File(finalPath).openWrite(encoding: utf8);
      sink.add([0xEF, 0xBB, 0xBF]);

      bool firstFile = true;
      int totalRecords = 0;

      for (final volume in volumes) {
        final csvPath = await databaseService.exportVolumeToCsv(volume);
        if (csvPath != null && await File(csvPath).exists()) {
          final file = File(csvPath);
          final lines = await file.readAsLines();

          if (lines.isNotEmpty) {
            if (firstFile) {
              // Scrivi header dal primo file
              sink.writeln(lines[0]);
              firstFile = false;
            }

            // Scrivi record (escludi header)
            for (int i = 1; i < lines.length; i++) {
              sink.writeln(lines[i]);
              totalRecords++;
            }

            await file.delete();
          }
        }
      }

      await sink.close();
      _addConsoleOutput('📊 Totale record da ${volumes.length} volumi: $totalRecords');

      return finalPath;
    } catch (e) {
      _addConsoleOutput('❌ Errore esportazione multipla volumi: $e');
      return null;
    }
  }

  Future<String?> _exportMultipleArchivi(List<String> archivi) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'collezioni_multiple_$timestamp.csv';
      final finalPath = '${tempDir.path}/$fileName';

      final sink = File(finalPath).openWrite(encoding: utf8);
      sink.add([0xEF, 0xBB, 0xBF]);

      bool firstFile = true;
      int totalRecords = 0;

      for (final archivio in archivi) {
        final csvPath = await databaseService.exportArchiveToCsv(archivio);
        if (csvPath != null && await File(csvPath).exists()) {
          final file = File(csvPath);
          final lines = await file.readAsLines();

          if (lines.isNotEmpty) {
            if (firstFile) {
              sink.writeln(lines[0]);
              firstFile = false;
            }

            for (int i = 1; i < lines.length; i++) {
              sink.writeln(lines[i]);
              totalRecords++;
            }

            await file.delete();
          }
        }
      }

      await sink.close();
      _addConsoleOutput('📊 Totale record da ${archivi.length} collezioni: $totalRecords');

      return finalPath;
    } catch (e) {
      _addConsoleOutput('❌ Errore esportazione multipla collezioni: $e');
      return null;
    }
  }

  Future<void> _saveExportLog(String filePath, int recordCount, Duration duration) async {
    try {
      final appDocDir = await getApplicationSupportDirectory();
      final logFile = File(p.join(appDocDir.path, 'csv_exports_log.csv'));

      final logEntry = '${DateTime.now().toIso8601String()};'
          '${p.basename(filePath)};'
          '$_exportType;'
          '$recordCount;'
          '${duration.inSeconds} secondi;'
          '${databaseService.activeCatalogDbName}\n';

      String logContent = '';
      if (await logFile.exists()) {
        logContent = await logFile.readAsString();
      } else {
        logContent = 'Data;NomeFile;Tipo;Record;Durata;Catalogo\n';
      }

      logContent += logEntry;
      await logFile.writeAsString(logContent);

      _addConsoleOutput('📋 Log salvato in: ${logFile.path}');
    } catch (e) {
      _addConsoleOutput('⚠️ Errore salvataggio log: $e');
    }
  }

  void _updateProgress(String status, double progress) {
    if (mounted) {
      setState(() {
        _status = status;
        _progress = progress;
      });
    }
  }

  void _copyToClipboard() {
    if (_generatedFilePath == null) {
      _showError('Nessun percorso da copiare');
      return;
    }

    Clipboard.setData(ClipboardData(text: _generatedFilePath!));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Percorso copiato negli appunti'),
        duration: Duration(seconds: 2),
      ),
    );
    _addConsoleOutput('📋 Percorso copiato negli appunti');
  }

  void _openFileExplorer() async {
    if (_generatedFilePath == null || !await File(_generatedFilePath!).exists()) {
      _showError('Nessun file disponibile');
      return;
    }

    try {
      if (Platform.isWindows) {
        final file = File(_generatedFilePath!);
        final directory = file.parent.path;
        final escapedPath = directory.replaceAll('/', '\\');
        await Process.run('explorer', [escapedPath]);
        _addConsoleOutput('📂 Apertura Esplora File: $escapedPath');
      } else if (Platform.isAndroid) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('File CSV'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('File generato con successo:'),
                const SizedBox(height: 8),
                Text(_generatedFilePath!, style: const TextStyle(fontFamily: 'monospace')),
                const SizedBox(height: 16),
                const Text('Il file si trova nella cartella temporanea dell\'app.'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      _showError('Impossibile aprire Esplora File: $e');
    }
  }

  void _clearConsole() {
    setState(() {
      _consoleOutput.clear();
    });
    _addConsoleOutput('🧹 Console pulita');
  }

  Widget _buildExportTypeInputs() {
    switch (_exportType) {
      case 'volume':
        return _buildVolumeSection();
      case 'Collezione':
        return _buildCollezioneSection();
      case 'autore':
        return _buildAutoreSection();
      case 'strumento':
        return _buildStrumentoSection();
      default:
        return Container();
    }
  }

  Widget _buildVolumeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Volume:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),

        // Campo di ricerca - VERSIONE CORRETTA (non invertita)
        TextField(
          controller: _searchVolumeController,
          decoration: InputDecoration(
            hintText: 'Cerca volumi...',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_searchVolumeController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      setState(() {
                        _searchVolumeController.clear();
                        _filteredVolumes = List.from(_volumes);
                      });
                    },
                  ),
                if (_selectedVolumes.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.deselect),
                    onPressed: _isProcessing ? null : () {
                      setState(() {
                        _selectedVolumes.clear();
                      });
                      _updateFileName();
                    },
                    tooltip: 'Deseleziona tutto',
                  ),
              ],
            ),
          ),
          enabled: !_isProcessing,
          onChanged: (value) {
            setState(() {
              _filteredVolumes = _volumes.where((volume) =>
                  volume.toLowerCase().contains(value.toLowerCase())
              ).toList();
            });
          },
        ),

        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              'Trovati: ${_filteredVolumes.length} di ${_volumes.length}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const Spacer(),
            if (_selectedVolumes.isNotEmpty)
              Text(
                'Selezionati: ${_selectedVolumes.length}',
                style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
              ),
          ],
        ),

        const SizedBox(height: 8),

        if (_volumes.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '⚠️ Nessun volume trovato nel catalogo attivo.',
              style: TextStyle(fontSize: 14),
            ),
          )
        else if (_filteredVolumes.isEmpty && _searchVolumeController.text.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Nessun volume contiene "${_searchVolumeController.text}"',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          )
        else if (_filteredVolumes.isNotEmpty)
            Container(
              constraints: BoxConstraints(
                maxHeight: _expandedVolumes ? double.infinity : 300,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  // Intestazione con pulsante espandi/comprimi
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: Colors.grey.shade50,
                    child: Row(
                      children: [
                        Checkbox(
                          value: _filteredVolumes.every((v) => _selectedVolumes.contains(v)),
                          tristate: true,
                          onChanged: _isProcessing ? null : (value) {
                            setState(() {
                              if (value == true) {
                                _selectedVolumes.addAll(
                                    _filteredVolumes.where((v) => !_selectedVolumes.contains(v))
                                );
                              } else {
                                _selectedVolumes.removeWhere((v) => _filteredVolumes.contains(v));
                              }
                            });
                            _updateFileName();
                          },
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Seleziona tutti',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(_expandedVolumes
                              ? Icons.expand_less
                              : Icons.expand_more),
                          onPressed: () {
                            setState(() {
                              _expandedVolumes = !_expandedVolumes;
                            });
                          },
                          tooltip: _expandedVolumes
                              ? 'Comprimi lista'
                              : 'Espandi lista',
                        ),
                        if (_selectedVolumes.isNotEmpty)
                          TextButton(
                            onPressed: _isProcessing ? null : () {
                              setState(() {
                                _selectedVolumes.clear();
                              });
                              _updateFileName();
                            },
                            child: const Text('Annulla selezione'),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Scrollbar(
                      thumbVisibility: true,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _filteredVolumes.length,
                        itemBuilder: (context, index) {
                          final volume = _filteredVolumes[index];
                          return CheckboxListTile(
                            title: Text(volume),
                            value: _selectedVolumes.contains(volume),
                            onChanged: _isProcessing ? null : (value) {
                              setState(() {
                                if (value == true) {
                                  _selectedVolumes.add(volume);
                                } else {
                                  _selectedVolumes.remove(volume);
                                }
                              });
                              _updateFileName();
                            },
                            secondary: _selectedVolumes.contains(volume)
                                ? Icon(Icons.check_box, color: Theme.of(context).primaryColor)
                                : Icon(Icons.check_box_outline_blank, color: Colors.grey.shade400),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),

        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 8),

        const Text('Oppure inserisci manualmente:'),
        const SizedBox(height: 8),
        TextField(
          controller: _volumeTextController,
          decoration: const InputDecoration(
            hintText: 'Nome del volume',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.text_fields),
          ),
          enabled: !_isProcessing,
          onChanged: (value) {
            setState(() {
              _selectedVolumes.clear();
            });
            _updateFileName();
          },
        ),

        if (_selectedVolumes.isNotEmpty || _volumeTextController.text.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _selectedVolumes.isNotEmpty
                            ? 'Selezionati ${_selectedVolumes.length} volumi'
                            : 'Inserito manualmente: ${_volumeTextController.text}',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
                if (_selectedVolumes.isNotEmpty && _selectedVolumes.length <= 5)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 24),
                    child: Text(
                      _selectedVolumes.join(', '),
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCollezioneSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Collezione (Archivio di provenienza):',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),

        // Campo di ricerca - VERSIONE CORRETTA (non invertita)
        TextField(
          controller: _searchArchivioController,
          decoration: InputDecoration(
            hintText: 'Cerca collezioni...',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_searchArchivioController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      setState(() {
                        _searchArchivioController.clear();
                        _filteredArchivi = List.from(_archivi);
                      });
                    },
                  ),
                if (_selectedCollezioni.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.deselect),
                    onPressed: _isProcessing ? null : () {
                      setState(() {
                        _selectedCollezioni.clear();
                      });
                      _updateFileName();
                    },
                    tooltip: 'Deseleziona tutto',
                  ),
              ],
            ),
          ),
          enabled: !_isProcessing,
          onChanged: (value) {
            setState(() {
              _filteredArchivi = _archivi.where((archivio) =>
                  archivio.toLowerCase().contains(value.toLowerCase())
              ).toList();
            });
          },
        ),

        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              'Trovati: ${_filteredArchivi.length} di ${_archivi.length}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const Spacer(),
            if (_selectedCollezioni.isNotEmpty)
              Text(
                'Selezionati: ${_selectedCollezioni.length}',
                style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
              ),
          ],
        ),

        const SizedBox(height: 8),

        if (_archivi.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '⚠️ Nessuna collezione trovata nel catalogo attivo.',
              style: TextStyle(fontSize: 14),
            ),
          )
        else if (_filteredArchivi.isEmpty && _searchArchivioController.text.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Nessuna collezione contiene "${_searchArchivioController.text}"',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          )
        else if (_filteredArchivi.isNotEmpty)
            Container(
              constraints: BoxConstraints(
                maxHeight: _expandedArchivi ? double.infinity : 300,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  // Intestazione con pulsante espandi/comprimi
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: Colors.grey.shade50,
                    child: Row(
                      children: [
                        Checkbox(
                          value: _filteredArchivi.every((a) => _selectedCollezioni.contains(a)),
                          tristate: true,
                          onChanged: _isProcessing ? null : (value) {
                            setState(() {
                              if (value == true) {
                                _selectedCollezioni.addAll(
                                    _filteredArchivi.where((a) => !_selectedCollezioni.contains(a))
                                );
                              } else {
                                _selectedCollezioni.removeWhere((a) => _filteredArchivi.contains(a));
                              }
                            });
                            _updateFileName();
                          },
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Seleziona tutti',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(_expandedArchivi
                              ? Icons.expand_less
                              : Icons.expand_more),
                          onPressed: () {
                            setState(() {
                              _expandedArchivi = !_expandedArchivi;
                            });
                          },
                          tooltip: _expandedArchivi
                              ? 'Comprimi lista'
                              : 'Espandi lista',
                        ),
                        if (_selectedCollezioni.isNotEmpty)
                          TextButton(
                            onPressed: _isProcessing ? null : () {
                              setState(() {
                                _selectedCollezioni.clear();
                              });
                              _updateFileName();
                            },
                            child: const Text('Annulla selezione'),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Scrollbar(
                      thumbVisibility: true,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _filteredArchivi.length,
                        itemBuilder: (context, index) {
                          final archivio = _filteredArchivi[index];
                          return CheckboxListTile(
                            title: Text(archivio),
                            value: _selectedCollezioni.contains(archivio),
                            onChanged: _isProcessing ? null : (value) {
                              setState(() {
                                if (value == true) {
                                  _selectedCollezioni.add(archivio);
                                } else {
                                  _selectedCollezioni.remove(archivio);
                                }
                              });
                              _updateFileName();
                            },
                            secondary: _selectedCollezioni.contains(archivio)
                                ? Icon(Icons.check_box, color: Theme.of(context).primaryColor)
                                : Icon(Icons.check_box_outline_blank, color: Colors.grey.shade400),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),

        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 8),

        const Text('Oppure inserisci manualmente:'),
        const SizedBox(height: 8),
        TextField(
          controller: _CollezioneTextController,
          decoration: const InputDecoration(
            hintText: 'Nome della collezione (archivio)',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.text_fields),
          ),
          enabled: !_isProcessing,
          onChanged: (value) {
            setState(() {
              _selectedCollezioni.clear();
            });
            _updateFileName();
          },
        ),

        if (_selectedCollezioni.isNotEmpty || _CollezioneTextController.text.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _selectedCollezioni.isNotEmpty
                            ? 'Selezionate ${_selectedCollezioni.length} collezioni'
                            : 'Inserita manualmente: ${_CollezioneTextController.text}',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
                if (_selectedCollezioni.isNotEmpty && _selectedCollezioni.length <= 5)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 24),
                    child: Text(
                      _selectedCollezioni.join(', '),
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAutoreSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Autore:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),

        // Campo di ricerca - VERSIONE CORRETTA (non invertita)
        TextField(
          controller: _searchAutoreController,
          decoration: InputDecoration(
            hintText: 'Cerca autori...',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_searchAutoreController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      setState(() {
                        _searchAutoreController.clear();
                        _filteredAutori = List.from(_autori);
                      });
                    },
                  ),
                if (_selectedAutori.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.deselect),
                    onPressed: _isProcessing ? null : () {
                      setState(() {
                        _selectedAutori.clear();
                      });
                      _updateFileName();
                    },
                    tooltip: 'Deseleziona tutto',
                  ),
              ],
            ),
          ),
          enabled: !_isProcessing,
          onChanged: (value) {
            setState(() {
              _filteredAutori = _autori.where((autore) =>
                  autore.toLowerCase().contains(value.toLowerCase())
              ).toList();
            });
          },
        ),

        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              'Trovati: ${_filteredAutori.length} di ${_autori.length}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const Spacer(),
            if (_selectedAutori.isNotEmpty)
              Text(
                'Selezionati: ${_selectedAutori.length}',
                style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
              ),
          ],
        ),

        const SizedBox(height: 8),

        if (_autori.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '⚠️ Nessun autore trovato nel catalogo attivo.',
              style: TextStyle(fontSize: 14),
            ),
          )
        else if (_filteredAutori.isEmpty && _searchAutoreController.text.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Nessun autore contiene "${_searchAutoreController.text}"',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          )
        else if (_filteredAutori.isNotEmpty)
            Container(
              constraints: BoxConstraints(
                maxHeight: _expandedAutori ? double.infinity : 300,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  // Intestazione con pulsante espandi/comprimi
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: Colors.grey.shade50,
                    child: Row(
                      children: [
                        Checkbox(
                          value: _filteredAutori.every((a) => _selectedAutori.contains(a)),
                          tristate: true,
                          onChanged: _isProcessing ? null : (value) {
                            setState(() {
                              if (value == true) {
                                _selectedAutori.addAll(
                                    _filteredAutori.where((a) => !_selectedAutori.contains(a))
                                );
                              } else {
                                _selectedAutori.removeWhere((a) => _filteredAutori.contains(a));
                              }
                            });
                            _updateFileName();
                          },
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Seleziona tutti',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(_expandedAutori
                              ? Icons.expand_less
                              : Icons.expand_more),
                          onPressed: () {
                            setState(() {
                              _expandedAutori = !_expandedAutori;
                            });
                          },
                          tooltip: _expandedAutori
                              ? 'Comprimi lista'
                              : 'Espandi lista',
                        ),
                        if (_selectedAutori.isNotEmpty)
                          TextButton(
                            onPressed: _isProcessing ? null : () {
                              setState(() {
                                _selectedAutori.clear();
                              });
                              _updateFileName();
                            },
                            child: const Text('Annulla selezione'),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Scrollbar(
                      thumbVisibility: true,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _filteredAutori.length,
                        itemBuilder: (context, index) {
                          final autore = _filteredAutori[index];
                          return CheckboxListTile(
                            title: Text(autore),
                            value: _selectedAutori.contains(autore),
                            onChanged: _isProcessing ? null : (value) {
                              setState(() {
                                if (value == true) {
                                  _selectedAutori.add(autore);
                                } else {
                                  _selectedAutori.remove(autore);
                                }
                              });
                              _updateFileName();
                            },
                            secondary: _selectedAutori.contains(autore)
                                ? Icon(Icons.check_box, color: Theme.of(context).primaryColor)
                                : Icon(Icons.check_box_outline_blank, color: Colors.grey.shade400),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),

        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 8),

        const Text('Oppure inserisci manualmente:'),
        const SizedBox(height: 8),
        TextField(
          controller: _autoreTextController,
          decoration: const InputDecoration(
            hintText: 'Nome dell\'autore',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.text_fields),
          ),
          enabled: !_isProcessing,
          onChanged: (value) {
            setState(() {
              _selectedAutori.clear();
            });
            _updateFileName();
          },
        ),

        if (_selectedAutori.isNotEmpty || _autoreTextController.text.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _selectedAutori.isNotEmpty
                            ? 'Selezionati ${_selectedAutori.length} autori'
                            : 'Inserito manualmente: ${_autoreTextController.text}',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
                if (_selectedAutori.isNotEmpty && _selectedAutori.length <= 5)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 24),
                    child: Text(
                      _selectedAutori.join(', '),
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStrumentoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Strumento:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),

        // Campo di ricerca - VERSIONE CORRETTA (non invertita)
        TextField(
          controller: _searchStrumentoController,
          decoration: InputDecoration(
            hintText: 'Cerca strumenti...',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_searchStrumentoController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      setState(() {
                        _searchStrumentoController.clear();
                        _filteredStrumenti = List.from(_strumenti);
                      });
                    },
                  ),
                if (_selectedStrumenti.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.deselect),
                    onPressed: _isProcessing ? null : () {
                      setState(() {
                        _selectedStrumenti.clear();
                      });
                      _updateFileName();
                    },
                    tooltip: 'Deseleziona tutto',
                  ),
              ],
            ),
          ),
          enabled: !_isProcessing,
          onChanged: (value) {
            setState(() {
              _filteredStrumenti = _strumenti.where((strumento) =>
                  strumento.toLowerCase().contains(value.toLowerCase())
              ).toList();
            });
          },
        ),

        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              'Trovati: ${_filteredStrumenti.length} di ${_strumenti.length}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const Spacer(),
            if (_selectedStrumenti.isNotEmpty)
              Text(
                'Selezionati: ${_selectedStrumenti.length}',
                style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
              ),
          ],
        ),

        const SizedBox(height: 8),

        if (_strumenti.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '⚠️ Nessuno strumento trovato nel catalogo attivo.',
              style: TextStyle(fontSize: 14),
            ),
          )
        else if (_filteredStrumenti.isEmpty && _searchStrumentoController.text.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Nessuno strumento contiene "${_searchStrumentoController.text}"',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          )
        else if (_filteredStrumenti.isNotEmpty)
            Container(
              constraints: BoxConstraints(
                maxHeight: _expandedStrumenti ? double.infinity : 300,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  // Intestazione con pulsante espandi/comprimi
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: Colors.grey.shade50,
                    child: Row(
                      children: [
                        Checkbox(
                          value: _filteredStrumenti.every((s) => _selectedStrumenti.contains(s)),
                          tristate: true,
                          onChanged: _isProcessing ? null : (value) {
                            setState(() {
                              if (value == true) {
                                _selectedStrumenti.addAll(
                                    _filteredStrumenti.where((s) => !_selectedStrumenti.contains(s))
                                );
                              } else {
                                _selectedStrumenti.removeWhere((s) => _filteredStrumenti.contains(s));
                              }
                            });
                            _updateFileName();
                          },
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Seleziona tutti',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(_expandedStrumenti
                              ? Icons.expand_less
                              : Icons.expand_more),
                          onPressed: () {
                            setState(() {
                              _expandedStrumenti = !_expandedStrumenti;
                            });
                          },
                          tooltip: _expandedStrumenti
                              ? 'Comprimi lista'
                              : 'Espandi lista',
                        ),
                        if (_selectedStrumenti.isNotEmpty)
                          TextButton(
                            onPressed: _isProcessing ? null : () {
                              setState(() {
                                _selectedStrumenti.clear();
                              });
                              _updateFileName();
                            },
                            child: const Text('Annulla selezione'),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Scrollbar(
                      thumbVisibility: true,
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _filteredStrumenti.length,
                        itemBuilder: (context, index) {
                          final strumento = _filteredStrumenti[index];
                          return CheckboxListTile(
                            title: Text(strumento),
                            value: _selectedStrumenti.contains(strumento),
                            onChanged: _isProcessing ? null : (value) {
                              setState(() {
                                if (value == true) {
                                  _selectedStrumenti.add(strumento);
                                } else {
                                  _selectedStrumenti.remove(strumento);
                                }
                              });
                              _updateFileName();
                            },
                            secondary: _selectedStrumenti.contains(strumento)
                                ? Icon(Icons.check_box, color: Theme.of(context).primaryColor)
                                : Icon(Icons.check_box_outline_blank, color: Colors.grey.shade400),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),

        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 8),

        const Text('Oppure inserisci manualmente:'),
        const SizedBox(height: 8),
        TextField(
          controller: _strumentoTextController,
          decoration: const InputDecoration(
            hintText: 'Nome dello strumento',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.text_fields),
          ),
          enabled: !_isProcessing,
          onChanged: (value) {
            setState(() {
              _selectedStrumenti.clear();
            });
            _updateFileName();
          },
        ),

        if (_selectedStrumenti.isNotEmpty || _strumentoTextController.text.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _selectedStrumenti.isNotEmpty
                            ? 'Selezionati ${_selectedStrumenti.length} strumenti'
                            : 'Inserito manualmente: ${_strumentoTextController.text}',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
                if (_selectedStrumenti.isNotEmpty && _selectedStrumenti.length <= 5)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 24),
                    child: Text(
                      _selectedStrumenti.join(', '),
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Esporta da Catalogo Attivo in formato CSV'),
        actions: [
          IconButton(
            onPressed: _isProcessing ? null : () {
              _addConsoleOutput('🔄 Ricaricamento dati dal catalogo attivo...');
              _loadCatalogData();
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Ricarica dati',
          ),
          if (_consoleOutput.isNotEmpty)
            IconButton(
              onPressed: _clearConsole,
              icon: const Icon(Icons.clear_all),
              tooltip: 'Pulisci console',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Selezione tipo esportazione
            const Text('Tipo di esportazione:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),

            DropdownButtonFormField<String>(
              value: _exportType,
              items: _exportOptions.map((option) {
                return DropdownMenuItem<String>(
                  value: option['value'] as String,
                  child: Text(option['label'] as String),
                );
              }).toList(),
              onChanged: _isProcessing ? null : (value) {
                if (value != null) {
                  setState(() {
                    _exportType = value;
                    // Reset selezione quando si cambia tipo
                    _selectedVolumes.clear();
                    _selectedCollezioni.clear();
                    _selectedAutori.clear();
                    _selectedStrumenti.clear();
                  });
                  _updateFileName();
                }
              },
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            // Input specifico per il tipo selezionato
            _buildExportTypeInputs(),

            const SizedBox(height: 16),

            // Nome file
            const Text('Nome file CSV:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _fileNameController,
              decoration: InputDecoration(
                hintText: 'Il nome sarà generato automaticamente',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _isProcessing ? null : () {
                    _updateFileName();
                    _addConsoleOutput('🔄 Nome file rigenerato');
                  },
                  tooltip: 'Rigenera nome file',
                ),
              ),
              enabled: !_isProcessing,
            ),
            const SizedBox(height: 4),
            const Text(
              'Puoi modificare il nome generato automaticamente prima di esportare',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),

            const SizedBox(height: 24),

            // Pulsante esporta
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _exportToCsv,
                icon: _isProcessing
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.file_download),
                label: Text(_isProcessing ? 'Esportazione in corso...' : 'Esporta CSV'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),

            // Barra di progresso
            if (_isProcessing)
              Column(
                children: [
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: _progress),
                  const SizedBox(height: 8),
                  Text(_status, textAlign: TextAlign.center),
                ],
              ),

            // Risultato esportazione
            if (_generatedFilePath != null && !_isProcessing)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  Card(
                    color: Colors.green.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.check_circle, color: Colors.green),
                              SizedBox(width: 8),
                              Text(
                                'Esportazione completata!',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text('File: ${p.basename(_generatedFilePath!)}'),
                          Text('Percorso: ${p.dirname(_generatedFilePath!)}'),
                          Text('Record esportati: $_exportedRecords'),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              ElevatedButton.icon(
                                onPressed: _openFileExplorer,
                                icon: const Icon(Icons.folder_open),
                                label: const Text('Apri cartella'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: _copyToClipboard,
                                icon: const Icon(Icons.content_copy),
                                label: const Text('Copia percorso'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 24),

            // Console output
            const Text('Log esportazione:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(4),
              ),
              height: 300,
              child: _consoleOutput.isEmpty
                  ? const Center(
                child: Text(
                  'La console mostrerà i dettagli dell\'esportazione',
                  style: TextStyle(color: Colors.grey),
                ),
              )
                  : ListView.builder(
                controller: _consoleScrollController,
                padding: const EdgeInsets.all(8.0),
                itemCount: _consoleOutput.length,
                itemBuilder: (context, index) {
                  final line = _consoleOutput[index];
                  return Text(
                    line,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}