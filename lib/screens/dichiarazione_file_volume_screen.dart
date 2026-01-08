/// dichiarazione_file_volume_screen.dart - VERSIONE COMPLETA E COMPATTA
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:livescore/main.dart';
import 'package:path_provider/path_provider.dart';

class DichiarazioneFileVolumeScreen extends StatefulWidget {
  const DichiarazioneFileVolumeScreen({super.key});

  @override
  _DichiarazioneFileVolumeScreenState createState() => _DichiarazioneFileVolumeScreenState();
}

class _DichiarazioneFileVolumeScreenState extends State<DichiarazioneFileVolumeScreen> {
  static const Color _orange800 = Color(0xFFEF6C00);
  static const Color _blue700 = Color(0xFF1976D2);
  static const Color _green700 = Color(0xFF388E3C);
  static const Color _redError = Color(0xFFD32F2F);

  String? _selectedFilePath;
  String? _selectedFileType;
  List<Map<String, dynamic>> _csvPreviewData = [];
  List<String> _csvHeaders = [];
  int _csvTotalRows = 0;
  bool _isPreviewLoaded = false;
  Map<String, String> _columnMapping = {};

  List<String> _availableDbColumns = [
    'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
    'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
    'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto', 'IdAutore'
  ];

  // Opzioni di importazione (compatte)
  bool _deduplicateVolumes = true;
  bool _createMissingVolumes = true;
  bool _preserveExisting = true;
  String _importMode = 'advanced';
  String _duplicateResolution = 'keep_latest';

  // Catalogo
  List<Map<String, dynamic>> _cataloghiDisponibili = [];
  String? _selectedCatalogDbName;

  // Cache
  List<Map<String, dynamic>> _tempCsvFiles = [];
  String? _selectedTempFile;

  // Stato
  bool _isLoading = false;
  bool _isImporting = false;
  int _currentImportProgress = 0;
  int _totalToImport = 0;

  // UI state
  bool _showAdvancedOptions = false;
  bool _showColumnMapping = false;
  bool _showPreview = false;

  @override
  void initState() {
    super.initState();
    _loadCataloghi();
    _loadTempCsvFiles();
    _resetColumnMapping();
  }

  void _resetColumnMapping() {
    _columnMapping = {
      'titolo': 'titolo',
      'volume': 'volume',
      'NumPag': 'NumPag',
      'PercResto': 'PercResto',
    };
  }

  Future<void> _loadCataloghi() async {
    try {
      final list = await databaseService.getAvailableVolumes();
      if (mounted) {
        setState(() {
          _cataloghiDisponibili = list;
          if (list.isNotEmpty) {
            _selectedCatalogDbName = gActiveCatalogDbName.isNotEmpty ? gActiveCatalogDbName : list.first['nome_file_db'];
          }
        });
      }
    } catch (e) {
      debugPrint('Errore caricamento cataloghi: $e');
    }
  }

  Future<void> _loadTempCsvFiles() async {
    try {
      final tempDir = await getTemporaryDirectory();
      if (!await tempDir.exists()) return;

      final files = await tempDir.list().toList();
      final csvFiles = files
          .where((entity) => entity is File && entity.path.toLowerCase().endsWith('.csv'))
          .cast<File>()
          .toList();

      csvFiles.sort((a, b) {
        try {
          return b.statSync().modified.compareTo(a.statSync().modified);
        } catch (e) { return 0; }
      });

      _tempCsvFiles = csvFiles.map((file) {
        final stat = file.statSync();
        return {
          'path': file.path,
          'name': p.basename(file.path),
          'size': stat.size,
          'sizeFormatted': _formatBytes(stat.size),
          'modified': stat.modified,
          'dateFormatted': stat.modified.toLocal().toString().substring(0, 16),
        };
      }).toList();

      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Errore caricamento cache: $e');
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1048576) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }

  Future<void> _loadCsvPreview(String filePath) async {
    if (!await File(filePath).exists()) {
      _showSnackBar('File non trovato');
      return;
    }

    setState(() {
      _isLoading = true;
      _isPreviewLoaded = false;
      _csvPreviewData = [];
      _csvHeaders = [];
    });

    try {
      String csvContent;
      try {
        csvContent = await File(filePath).readAsString(encoding: utf8);
      } catch (_) {
        csvContent = await File(filePath).readAsString(encoding: latin1);
      }

      if (csvContent.startsWith('\uFEFF')) csvContent = csvContent.substring(1);

      final lines = csvContent
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();

      if (lines.isEmpty) {
        _showSnackBar('CSV vuoto');
        return;
      }

      final firstLine = lines[0];
      final separator = firstLine.contains(';') ? ';' : ',';

      List<String> parseCsvLine(String line) {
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
        return result.map((s) => s.trim().replaceAll('"', '')).toList();
      }

      _csvHeaders = parseCsvLine(firstLine);
      final maxPreviewLines = lines.length > 6 ? 5 : lines.length - 1;
      _csvPreviewData = [];

      for (int i = 1; i <= maxPreviewLines && i < lines.length; i++) {
        final values = parseCsvLine(lines[i]);
        final row = <String, dynamic>{};
        for (int j = 0; j < _csvHeaders.length && j < values.length; j++) {
          row[_csvHeaders[j]] = values[j];
        }
        _csvPreviewData.add(row);
      }

      _csvTotalRows = lines.length - 1;
      _autoMapColumns();

      if (mounted) {
        setState(() {
          _isPreviewLoaded = true;
          _isLoading = false;
          _showPreview = true;
        });
      }
    } catch (e) {
      debugPrint('Errore lettura CSV: $e');
      _showSnackBar('Errore CSV: ${e.toString().split('\n').first}');
      if (mounted) setState(() { _isLoading = false; });
    }
  }

  void _autoMapColumns() {
    final Map<String, List<String>> commonNames = {
      'titolo': ['titolo', 'Titolo', 'TITOLO', 'Title', 'Nome'],
      'autore': ['autore', 'Autore', 'AUTORE', 'Author'],
      'volume': ['volume', 'Volume', 'VOLUME', 'vol'],
      'strumento': ['strumento', 'Strumento', 'Instrument'],
      'NumPag': ['NumPag', 'numpag', 'Pagine', 'Pages'],
      'PercResto': ['PercResto', 'Percorso', 'percorso', 'Path'],
      'ArchivioProvenienza': ['ArchivioProvenienza', 'archivio', 'Archivio'],
      'TipoDocu': ['TipoDocu', 'Tipo', 'Type'],
      'PrimoLink': ['PrimoLink', 'Link', 'link'],
      'IdVolume': ['IdVolume', 'IDVolume', 'id_volume'],
      'IdAutore': ['IdAutore', 'IDAutore', 'id_autore'],
      'IdBra': ['IdBra', 'IDBra', 'id_bra'],
      'TipoMulti': ['TipoMulti', 'TipoMulti', 'tipo_multi'],
    };

    final Map<String, String> tempMapping = <String, String>{};

    // Corrispondenze esatte
    for (final csvHeader in _csvHeaders) {
      final headerLower = csvHeader.trim().toLowerCase();
      for (final entry in commonNames.entries) {
        if (tempMapping.containsKey(entry.key)) continue;
        for (final possibleName in entry.value) {
          if (headerLower == possibleName.toLowerCase()) {
            tempMapping[entry.key] = csvHeader;
            break;
          }
        }
      }
    }

    // Mantieni mappature obbligatorie
    final requiredColumns = ['titolo', 'volume', 'NumPag', 'PercResto'];
    for (final col in requiredColumns) {
      if (_columnMapping.containsKey(col) && _columnMapping[col]!.isNotEmpty) {
        tempMapping[col] = _columnMapping[col]!;
      }
    }

    _columnMapping.clear();
    _columnMapping.addAll(tempMapping);
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        final filePath = result.files.single.path!;
        setState(() {
          _selectedFilePath = filePath;
          _selectedTempFile = null;
          _selectedFileType = 'CSV';
        });
        await _loadCsvPreview(filePath);
      }
    } catch (e) {
      _showSnackBar('Errore selezione: $e');
    }
  }

  Future<void> _pickFileFromCache() async {
    if (_tempCsvFiles.isEmpty) {
      await _loadTempCsvFiles();
      if (_tempCsvFiles.isEmpty) {
        _showSnackBar('Nessun CSV in cache');
        return;
      }
    }

    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cache CSV'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  itemCount: _tempCsvFiles.length,
                  itemBuilder: (context, index) {
                    final file = _tempCsvFiles[index];
                    return ListTile(
                      title: Text(file['name'], overflow: TextOverflow.ellipsis),
                      subtitle: Text('${file['sizeFormatted']} - ${file['dateFormatted']}'),
                      trailing: _selectedTempFile == file['path']
                          ? const Icon(Icons.check, color: Colors.green)
                          : null,
                      onTap: () => Navigator.pop(context, file),
                    );
                  },
                ),
              ),
              if (_tempCsvFiles.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(
                    '${_tempCsvFiles.length} file, ${_formatBytes(_tempCsvFiles.fold<int>(0, (sum, file) => sum + (file['size'] as int)))}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_tempCsvFiles.isNotEmpty) {
                Navigator.pop(context, _tempCsvFiles.first);
              }
            },
            child: const Text('Più recente'),
          ),
        ],
      ),
    );

    if (selected != null) {
      setState(() {
        _selectedTempFile = selected['path'];
        _selectedFilePath = selected['path'];
        _selectedFileType = 'Cache';
      });
      await _loadCsvPreview(selected['path']);
    }
  }

  Future<void> _importFileAdvanced() async {
    final fileToImport = _selectedTempFile ?? _selectedFilePath;

    if (fileToImport == null || _selectedCatalogDbName == null) {
      _showSnackBar('Seleziona file e catalogo');
      return;
    }

    final file = File(fileToImport);
    if (!await file.exists()) {
      _showSnackBar('File non esiste');
      return;
    }

    // Verifica mappatura minima
    final requiredColumns = ['titolo', 'volume', 'NumPag', 'PercResto'];
    for (final col in requiredColumns) {
      if (_columnMapping[col] == null || _columnMapping[col]!.isEmpty) {
        _showSnackBar('Mappa colonna: $col');
        return;
      }
    }

    setState(() {
      _isImporting = true;
      _currentImportProgress = 0;
      _totalToImport = _csvTotalRows;
    });

    try {
      debugPrint("🚀 Import avanzato avviato");

      final Map<String, String> safeColumnMapping = {};
      for (final entry in _columnMapping.entries) {
        safeColumnMapping[entry.key] = entry.value;
      }

      void updateProgress(int current, int total) {
        if (mounted) {
          setState(() {
            _currentImportProgress = current;
            _totalToImport = total;
          });
        }
      }

      final result = await databaseService.advancedCsvImport(
        fileToImport,
        _selectedCatalogDbName!,
        columnMapping: safeColumnMapping,
        deduplicate: _deduplicateVolumes,
        createMissingVolumes: _createMissingVolumes,
        preserveExisting: _preserveExisting,
        duplicateResolution: _duplicateResolution,
        onProgress: updateProgress,
      ).timeout(const Duration(seconds: 30), onTimeout: () {
        return {
          'success': false,
          'error': 'Timeout',
          'imported_count': 0,
        };
      });

      if (mounted) {
        setState(() { _isImporting = false; });

        if (result['success'] == true) {
          final importedCount = result['imported_count'] ?? 0;
          if (importedCount > 0) {
            _showSuccessDialog(importedCount, result);
          } else {
            _showWarningDialog(result);
          }
        } else {
          _showErrorDialog(result['error']?.toString() ?? 'Errore', result);
        }
      }
    } catch (e) {
      debugPrint("❌ Errore import: $e");
      if (mounted) {
        setState(() { _isImporting = false; });
        _showErrorDialog(e.toString(), {'imported_count': 0});
      }
    }
  }

  Future<void> _importFileSimple() async {
    final fileToImport = _selectedTempFile ?? _selectedFilePath;

    if (fileToImport == null || _selectedCatalogDbName == null) {
      _showSnackBar('Seleziona file e catalogo');
      return;
    }

    setState(() => _isImporting = true);

    try {
      final count = await databaseService.importFromCsv(fileToImport, _selectedCatalogDbName!);

      if (mounted) {
        setState(() => _isImporting = false);
        _showSuccessDialog(count, {'imported_count': count});
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isImporting = false);
        _showErrorDialog(e.toString(), {'imported_count': 0});
      }
    }
  }

  void _showSuccessDialog(int count, Map<String, dynamic> result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 10),
            Text('Successo'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Importati $count record', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (result['post_import_stats'] != null)
              Text('Volumi: ${result['post_import_stats']?['volume_count'] ?? 0}'),
            if (result['duration_ms'] != null)
              Text('Durata: ${result['duration_ms']}ms'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showWarningDialog(Map<String, dynamic> result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Attenzione'),
        content: const Text('Importazione completata ma 0 record inseriti.\n\nPossibili cause:\n• Tutti i record sono duplicati\n• Mappatura errata\n• Database già aggiornato'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() { _deduplicateVolumes = false; });
              _importFileAdvanced();
            },
            child: const Text('Prova senza deduplica'),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String error, Map<String, dynamic> result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Errore'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(error.length > 200 ? '${error.substring(0, 200)}...' : error),
            const SizedBox(height: 10),
            if (result['imported_count'] != null && result['imported_count'] > 0)
              Text('Parzialmente importati: ${result['imported_count']}'),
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

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? _redError : _orange800,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ========== WIDGET COMPATTI ==========

  Widget _buildFileSection() {
    return ExpansionTile(
      title: const Text('📁 FILE CSV', style: TextStyle(fontWeight: FontWeight.bold)),
      initiallyExpanded: _selectedFilePath == null,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _pickFile,
                      icon: const Icon(Icons.folder_open, size: 18),
                      label: const Text('Sfoglia'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _pickFileFromCache,
                      icon: const Icon(Icons.cached, size: 18),
                      label: const Text('Cache'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _orange800,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
              if (_selectedFilePath != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.file_copy, size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        p.basename(_selectedFilePath!),
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
              if (_tempCsvFiles.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Cache: ${_tempCsvFiles.length} file disponibili',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOptionsSection() {
    return ExpansionTile(
      title: const Text('⚙️ OPZIONI', style: TextStyle(fontWeight: FontWeight.bold)),
      initiallyExpanded: false,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            children: [
              // Modalità
              Row(
                children: [
                  const Text('Modalità:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(width: 16),
                  ChoiceChip(
                    label: const Text('Semplice'),
                    selected: _importMode == 'simple',
                    onSelected: (v) => setState(() => _importMode = 'simple'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Avanzata'),
                    selected: _importMode == 'advanced',
                    onSelected: (v) => setState(() => _importMode = 'advanced'),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Opzioni avanzate (solo se modalità avanzata)
              if (_importMode == 'advanced') ...[
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Deduplica volumi:'),
                        Switch(
                          value: _deduplicateVolumes,
                          onChanged: (v) => setState(() => _deduplicateVolumes = v),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Crea volumi mancanti:'),
                        Switch(
                          value: _createMissingVolumes,
                          onChanged: (v) => setState(() => _createMissingVolumes = v),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Mantieni esistenti:'),
                        Switch(
                          value: _preserveExisting,
                          onChanged: (v) => setState(() => _preserveExisting = v),
                        ),
                      ],
                    ),
                    if (_deduplicateVolumes) ...[
                      const SizedBox(height: 8),
                      const Text('Strategia deduplicazione:', style: TextStyle(fontWeight: FontWeight.bold)),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Più recente'),
                            selected: _duplicateResolution == 'keep_latest',
                            onSelected: (v) => setState(() => _duplicateResolution = 'keep_latest'),
                          ),
                          ChoiceChip(
                            label: const Text('Più completo'),
                            selected: _duplicateResolution == 'keep_most_complete',
                            onSelected: (v) => setState(() => _duplicateResolution = 'keep_most_complete'),
                          ),
                          ChoiceChip(
                            label: const Text('Unisci'),
                            selected: _duplicateResolution == 'merge',
                            onSelected: (v) => setState(() => _duplicateResolution = 'merge'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCatalogSection() {
    return ExpansionTile(
      title: const Text('🗂️ CATALOGO', style: TextStyle(fontWeight: FontWeight.bold)),
      initiallyExpanded: _selectedCatalogDbName == null,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: DropdownButtonFormField<String>(
            value: _selectedCatalogDbName,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              labelText: 'Seleziona catalogo',
            ),
            items: _cataloghiDisponibili.map((c) {
              final nomeCatalogo = c['nome_catalogo'] ?? 'Senza nome';
              final nomeFileDb = c['nome_file_db'] ?? '';
              final conteggioBrani = c['conteggio_brani'] ?? 0;

              // STRINGA PIÙ COMPATTA
              final displayText = '$nomeCatalogo\n($nomeFileDb, $conteggioBrani brani)';

              return DropdownMenuItem<String>(
                value: nomeFileDb,
                child: Text(
                  displayText,
                  style: const TextStyle(fontSize: 13),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (val) => setState(() => _selectedCatalogDbName = val),
            isExpanded: true,
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewSection() {
    if (!_isPreviewLoaded) return Container();

    return ExpansionTile(
      title: Row(
        children: [
          const Text('👁️ ANTEPRIMA', style: TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          Chip(label: Text('$_csvTotalRows righe')),
        ],
      ),
      initiallyExpanded: _showPreview,
      onExpansionChanged: (expanded) => setState(() => _showPreview = expanded),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Mini tabella anteprima
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 12,
                    horizontalMargin: 8,
                    headingRowHeight: 30,
                    dataRowHeight: 28,
                    columns: _csvHeaders.take(5).map((header) {
                      return DataColumn(
                        label: SizedBox(
                          width: 100,
                          child: Text(
                            header,
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      );
                    }).toList(),
                    rows: _csvPreviewData.take(3).map((row) {
                      return DataRow(
                        cells: _csvHeaders.take(5).map((header) {
                          final value = row[header]?.toString() ?? '';
                          return DataCell(
                            SizedBox(
                              width: 100,
                              child: Tooltip(
                                message: value,
                                child: Text(
                                  value.length > 15 ? '${value.substring(0, 15)}...' : value,
                                  style: const TextStyle(fontSize: 9),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Mappatura colonne espandibile
              ExpansionTile(
                title: const Text('Mappatura Colonne', style: TextStyle(fontSize: 14)),
                initiallyExpanded: false,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: _availableDbColumns.map((dbColumn) {
                      final currentMapping = _columnMapping[dbColumn] ?? '';
                      return InputChip(
                        label: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(dbColumn, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 10)),
                            Text(currentMapping.isEmpty ? 'Non mappato' : currentMapping,
                                style: TextStyle(fontSize: 9, color: currentMapping.isEmpty ? Colors.red : Colors.green)),
                          ],
                        ),
                        onPressed: () => _showColumnMappingDialog(dbColumn),
                        backgroundColor: currentMapping.isEmpty ? Colors.red[50] : Colors.green[50],
                      );
                    }).toList(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showColumnMappingDialog(String dbColumn) {
    final currentMapping = _columnMapping[dbColumn] ?? '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Mappa: $dbColumn'),
        content: SizedBox(
          width: double.maxFinite,
          child: DropdownButtonFormField<String>(
            value: currentMapping.isNotEmpty ? currentMapping : null,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Seleziona colonna CSV',
            ),
            items: [
              const DropdownMenuItem<String>(
                value: '',
                child: Text('-- Non mappare --'),
              ),
              ..._csvHeaders.map((csvHeader) {
                return DropdownMenuItem<String>(
                  value: csvHeader,
                  child: Text(csvHeader),
                );
              }).toList(),
            ],
            onChanged: (value) {
              setState(() {
                _columnMapping[dbColumn] = value ?? '';
              });
              Navigator.pop(context);
            },
            isExpanded: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() { _autoMapColumns(); });
              Navigator.pop(context);
            },
            child: const Text('Auto-mappa'),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressIndicator() {
    if (!_isImporting || _totalToImport == 0) return Container();

    final percent = (_currentImportProgress / _totalToImport * 100).clamp(0, 100).toInt();

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          LinearProgressIndicator(
            value: _currentImportProgress / _totalToImport,
            backgroundColor: Colors.blue[100],
            color: _orange800,
            minHeight: 10,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Progresso: $_currentImportProgress/$_totalToImport'),
              Text('$percent%', style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Importa da CSV'),
        backgroundColor: _orange800,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadTempCsvFiles();
              _loadCataloghi();
            },
            tooltip: 'Aggiorna',
          ),
        ],
      ),
      body: Column(
        children: [
          // Progress indicator (se in corso)
          if (_isImporting) _buildProgressIndicator(),

          // Contenuto principale (scrollabile)
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // File selection
                  Card(
                    margin: const EdgeInsets.all(12),
                    child: _buildFileSection(),
                  ),

                  // Options
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    child: _buildOptionsSection(),
                  ),

                  // Catalog
                  Card(
                    margin: const EdgeInsets.all(12),
                    child: _buildCatalogSection(),
                  ),

                  // Preview (se disponibile)
                  if (_isPreviewLoaded)
                    Card(
                      margin: const EdgeInsets.all(12),
                      child: _buildPreviewSection(),
                    ),

                  // Import button
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: (_isLoading || _isImporting) ? null :
                        (_importMode == 'advanced' ? _importFileAdvanced : _importFileSimple),
                        icon: _isImporting
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                            : const Icon(Icons.cloud_upload),
                        label: Text(
                          _isImporting ? 'IMPORT IN CORSO...' :
                          'AVVIA IMPORT ${_importMode.toUpperCase()}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _importMode == 'advanced' ? _orange800 : _blue700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),

          // Loading overlay
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.orange),
                    SizedBox(height: 16),
                    Text('Caricamento...', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}