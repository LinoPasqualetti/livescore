/// dichiarazione_file_volume_screen.dart - VERSIONE COMPLETA E CORRETTA
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:livescore/main.dart';

class DichiarazioneFileVolumeScreen extends StatefulWidget {
  const DichiarazioneFileVolumeScreen({super.key});

  @override
  _DichiarazioneFileVolumeScreenState createState() => _DichiarazioneFileVolumeScreenState();
}

class _DichiarazioneFileVolumeScreenState extends State<DichiarazioneFileVolumeScreen> {
  String? _selectedFilePath;
  String? _selectedFileType;

  // Stato per anteprima CSV
  List<Map<String, dynamic>> _csvPreviewData = [];
  List<String> _csvHeaders = [];
  int _csvTotalRows = 0;
  bool _isPreviewLoaded = false;

  // Mappatura colonne
  Map<String, String> _columnMapping = {};
  List<String> _availableDbColumns = [
    'IdBra', 'TipoMulti', 'TipoDocu', 'titolo', 'autore',
    'strumento', 'ArchivioProvenienza', 'volume', 'NumPag',
    'NumOrig', 'PrimoLink', 'IdVolume', 'PercRadice', 'PercResto', 'IdAutore'
  ];

  // Opzioni di importazione
  bool _deduplicateVolumes = true;
  bool _createMissingVolumes = true;
  bool _preserveExisting = true;
  String _importMode = 'advanced';
  String _duplicateResolution = 'keep_latest'; // 'keep_latest', 'keep_most_complete', 'merge'

  // Statistiche
  Map<String, dynamic> _importStats = {};

  // Per la selezione del catalogo di destinazione
  List<Map<String, dynamic>> _cataloghiDisponibili = [];
  String? _selectedCatalogDbName;

  // File dalla cache
  List<Map<String, dynamic>> _tempCsvFiles = [];
  String? _selectedTempFile;

  bool _isLoading = false;
  bool _isImporting = false;
  int _currentImportProgress = 0;
  int _totalToImport = 0;

  @override
  void initState() {
    super.initState();
    _loadCataloghi();
    _loadTempCsvFiles();
    _resetColumnMapping();
  }

  // Resetta mappatura colonne
  void _resetColumnMapping() {
    _columnMapping = {
      'titolo': 'titolo',
      'volume': 'volume',
      'NumPag': 'NumPag',
      'PercResto': 'PercResto',
    };
  }

  Future<void> _loadCataloghi() async {
    final list = await databaseService.getAvailableVolumes();
    setState(() {
      _cataloghiDisponibili = list;
      if (list.isNotEmpty) {
        _selectedCatalogDbName = gActiveCatalogDbName.isNotEmpty ? gActiveCatalogDbName : list.first['nome_file_db'];
      }
    });
  }

  Future<void> _loadTempCsvFiles() async {
    try {
      _tempCsvFiles = await databaseService.getTempCsvFiles();
      setState(() {});
    } catch (e) {
      debugPrint('Errore caricamento file cache: $e');
    }
  }

  // Leggi anteprima CSV
  Future<void> _loadCsvPreview(String filePath) async {
    if (!await File(filePath).exists()) {
      _showSnackBar('File non trovato', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _isPreviewLoaded = false;
      _csvPreviewData = [];
      _csvHeaders = [];
    });

    try {
      // Leggi il file
      String csvContent;
      try {
        csvContent = await File(filePath).readAsString(encoding: utf8);
      } catch (_) {
        csvContent = await File(filePath).readAsString(encoding: latin1);
      }

      // Rimuovi BOM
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
        _showSnackBar('File CSV vuoto', isError: true);
        return;
      }

      // Determina separatore
      final firstLine = lines[0];
      final separator = firstLine.contains(';') ? ';' : ',';

      // Funzione per parsare CSV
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

      // Leggi header
      _csvHeaders = parseCsvLine(firstLine);

      // Leggi prime 10 righe per anteprima
      final maxPreviewLines = lines.length > 11 ? 10 : lines.length - 1;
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

      // Auto-mappatura intelligente
      _autoMapColumns();

      setState(() {
        _isPreviewLoaded = true;
        _isLoading = false;
      });

    } catch (e) {
      debugPrint('Errore lettura CSV: $e');
      _showSnackBar('Errore lettura CSV: $e', isError: true);
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Auto-mappatura colonne intelligente
  void _autoMapColumns() {
    final Map<String, List<String>> commonNames = {
      'titolo': ['titolo', 'Titolo', 'TITOLO', 'Title', 'Nome', 'name', 'Name'],
      'autore': ['autore', 'Autore', 'AUTORE', 'Author', 'Compositore'],
      'volume': ['volume', 'Volume', 'VOLUME', 'Tomo', 'tome', 'book'],
      'strumento': ['strumento', 'Strumento', 'Instrument', 'instrumento'],
      'NumPag': ['NumPag', 'numpag', 'Pagine', 'Pages', 'NumeroPagine', 'pages'],
      'PercResto': ['PercResto', 'Percorso', 'percorso', 'Path', 'path', 'File', 'file', 'NomeFile'],
      'ArchivioProvenienza': ['ArchivioProvenienza', 'archivio', 'Archivio', 'Provenienza', 'Source'],
      'TipoDocu': ['TipoDocu', 'Tipo', 'Type', 'TipoDocumento'],
      'PrimoLink': ['PrimoLink', 'Link', 'link', 'URL', 'url'],
      'IdVolume': ['IdVolume', 'IDVolume', 'id_volume', 'VolumeID'],
      'IdAutore': ['IdAutore', 'IDAutore', 'id_autore', 'AutoreID'],
    };

    for (final csvHeader in _csvHeaders) {
      final headerLower = csvHeader.toLowerCase();

      for (final entry in commonNames.entries) {
        final dbColumn = entry.key;
        final possibleNames = entry.value;

        for (final possibleName in possibleNames) {
          if (headerLower.contains(possibleName.toLowerCase()) ||
              possibleName.toLowerCase().contains(headerLower)) {
            _columnMapping[dbColumn] = csvHeader;
            break;
          }
        }
      }
    }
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

        // Carica anteprima
        await _loadCsvPreview(filePath);
      }
    } catch (e) {
      debugPrint('Errore pick file: $e');
      _showSnackBar('Errore selezione file: $e', isError: true);
    }
  }

  Future<void> _pickFileFromCache() async {
    if (_tempCsvFiles.isEmpty) {
      await _loadTempCsvFiles();
      if (_tempCsvFiles.isEmpty) {
        _showSnackBar('Nessun file CSV trovato nella cache', isError: true);
        return;
      }
    }

    // Mostra dialog per selezionare
    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('File dalla Cache'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: Column(
            children: [
              // Intestazione
              const Padding(
                padding: EdgeInsets.only(bottom: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('Nome', style: TextStyle(fontWeight: FontWeight.bold))),
                    Text('Dimensione', style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              // Lista file
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _tempCsvFiles.length,
                  itemBuilder: (context, index) {
                    final file = _tempCsvFiles[index];
                    final isSelected = _selectedTempFile == file['path'];

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: isSelected ? Colors.blue[50] : null,
                      child: ListTile(
                        title: Text(
                          file['name'],
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        subtitle: Text('${file['sizeFormatted']} - ${file['dateFormatted']}'),
                        trailing: isSelected
                            ? const Icon(Icons.check, color: Colors.green)
                            : null,
                        onTap: () => Navigator.pop(context, file),
                      ),
                    );
                  },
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
            onPressed: () async {
              await _loadTempCsvFiles();
              if (mounted) setState(() {});
            },
            child: const Text('Aggiorna'),
          ),
        ],
      ),
    );

    if (selected != null) {
      setState(() {
        _selectedTempFile = selected['path'];
        _selectedFilePath = selected['path'];
        _selectedFileType = 'CSV dalla Cache';
      });

      // Carica anteprima
      await _loadCsvPreview(selected['path']);

      _showSnackBar('File selezionato: ${selected['name']}');
    }
  }

  // Importazione avanzata
  Future<void> _importFileAdvanced() async {
    String? fileToImport;

    // Determina quale file usare
    if (_selectedTempFile != null) {
      fileToImport = _selectedTempFile;
    } else if (_selectedFilePath != null) {
      fileToImport = _selectedFilePath;
    }

    if (fileToImport == null || _selectedCatalogDbName == null) {
      _showSnackBar('Seleziona un file e un catalogo di destinazione', isError: true);
      return;
    }

    // Verifica che il file esista
    final file = File(fileToImport);
    if (!await file.exists()) {
      _showSnackBar('Il file selezionato non esiste più', isError: true);
      return;
    }

    // Verifica mappatura minima
    final requiredColumns = ['titolo', 'volume', 'NumPag', 'PercResto'];
    bool missingRequired = false;
    String missingColumns = '';

    for (final col in requiredColumns) {
      if (_columnMapping[col] == null || _columnMapping[col]!.isEmpty) {
        missingRequired = true;
        missingColumns += '$col, ';
      }
    }

    if (missingRequired) {
      _showSnackBar('Mappatura incompleta. Colonne obbligatorie mancanti: ${missingColumns.substring(0, missingColumns.length - 2)}',
          isError: true);
      return;
    }

    setState(() {
      _isImporting = true;
      _currentImportProgress = 0;
      _totalToImport = _csvTotalRows;
    });

    try {
      debugPrint("🚀 Avvio importazione avanzata CSV in $_selectedCatalogDbName...");
      debugPrint("📁 File: $fileToImport");
      debugPrint("📊 Mappatura colonne: $_columnMapping");
      debugPrint("⚙️ Opzioni: deduplica=$_deduplicateVolumes, strategia=$_duplicateResolution");

      // Callback per aggiornare progresso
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
        columnMapping: _columnMapping,
        deduplicate: _deduplicateVolumes,
        createMissingVolumes: _createMissingVolumes,
        preserveExisting: _preserveExisting,
        duplicateResolution: _duplicateResolution,
        onProgress: updateProgress,
      );

      if (mounted) {
        setState(() {
          _isImporting = false;
          _importStats = result;
        });

        if (result['success'] == true) {
          _showAdvancedSuccessDialog(result);
        } else {
          _showSnackBar('Errore durante l\'importazione: ${result['error']}', isError: true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isImporting = false);
        _showSnackBar('Errore durante l\'importazione: $e', isError: true);
      }
    }
  }

  // Importazione semplice (backward compatibility)
  Future<void> _importFileSimple() async {
    String? fileToImport;

    if (_selectedTempFile != null) {
      fileToImport = _selectedTempFile;
    } else if (_selectedFilePath != null) {
      fileToImport = _selectedFilePath;
    }

    if (fileToImport == null || _selectedCatalogDbName == null) {
      _showSnackBar('Seleziona un file e un catalogo di destinazione', isError: true);
      return;
    }

    final file = File(fileToImport);
    if (!await file.exists()) {
      _showSnackBar('Il file selezionato non esiste più', isError: true);
      return;
    }

    setState(() => _isImporting = true);

    try {
      debugPrint("🚀 Avvio importazione semplice CSV in $_selectedCatalogDbName...");

      final count = await databaseService.importFromCsv(fileToImport, _selectedCatalogDbName!);

      if (mounted) {
        setState(() => _isImporting = false);
        _showSuccessDialog(count);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isImporting = false);
        _showSnackBar('Errore durante l\'importazione: $e', isError: true);
      }
    }
  }

  void _showSuccessDialog(int count) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [Icon(Icons.check_circle, color: Colors.green), SizedBox(width: 10), Text('Successo')],
        ),
        content: Text('Importazione completata.\n\nSono stati inseriti $count spartiti nel catalogo selezionato.'),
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

  // Dialog di successo avanzato
  void _showAdvancedSuccessDialog(Map<String, dynamic> result) {
    final stats = result['post_import_stats'] ?? {};
    final importedCount = result['imported_count'] ?? 0;
    final duration = result['duration_ms'] ?? 0;
    final preStats = result['pre_import_stats'] ?? {};

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [Icon(Icons.check_circle, color: Colors.green), SizedBox(width: 10), Text('Importazione Completata')],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('✅ $importedCount record importati', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Divider(),
              const Text('📊 Statistiche:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Text('• Record totali: ${stats['total_records'] ?? 0} (prima: ${preStats['total_records'] ?? 0})'),
              Text('• Volumi: ${stats['volume_count'] ?? 0} (prima: ${preStats['volume_count'] ?? 0})'),
              Text('• Brani: ${stats['piece_count'] ?? 0} (prima: ${preStats['piece_count'] ?? 0})'),
              const SizedBox(height: 5),
              Text('⏱️ Durata: ${duration}ms'),
              const SizedBox(height: 10),
              const Text('⚙️ Opzioni applicate:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Text('• Modalità: ${_importMode == 'advanced' ? 'Avanzata' : 'Semplice'}'),
              Text('• Deduplicazione: ${_deduplicateVolumes ? 'SÌ' : 'NO'}'),
              if (_deduplicateVolumes)
                Text('  Strategia: ${_getDuplicateResolutionDescription()}'),
              Text('• Creazione volumi: ${_createMissingVolumes ? 'SÌ' : 'NO'}'),
              Text('• Mantieni esistenti: ${_preserveExisting ? 'SÌ' : 'NO'}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('OK'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Torna alla home o refresh
            },
            child: const Text('Vedi catalogo'),
          ),
        ],
      ),
    );
  }

  String _getDuplicateResolutionDescription() {
    switch (_duplicateResolution) {
      case 'keep_latest':
        return 'Mantieni più recente';
      case 'keep_most_complete':
        return 'Mantieni più completo';
      case 'merge':
        return 'Unisci dati';
      default:
        return 'Sconosciuta';
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.orange,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Widget per anteprima CSV
  Widget _buildCsvPreview() {
    if (!_isPreviewLoaded) return Container();

    return Card(
      elevation: 3,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'ANTEPRIMA CSV',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Chip(
                  label: Text('$_csvTotalRows righe'),
                  backgroundColor: Colors.blue[100],
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Prime 10 righe del file:',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 10),

            // Tabella anteprima
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 12,
                horizontalMargin: 0,
                columns: _csvHeaders.take(6).map((header) {
                  return DataColumn(
                    label: SizedBox(
                      width: 120,
                      child: Text(
                        header,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                }).toList(),
                rows: _csvPreviewData.take(5).map((row) {
                  return DataRow(
                    cells: _csvHeaders.take(6).map((header) {
                      final value = row[header]?.toString() ?? '';
                      return DataCell(
                        SizedBox(
                          width: 120,
                          child: Text(
                            value.length > 20 ? '${value.substring(0, 20)}...' : value,
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 15),
            const Divider(),

            // Info mappatura
            const Text(
              'MAPPATURA COLONNE RILEVATA:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _columnMapping.entries.map((entry) {
                if (entry.value.isNotEmpty) {
                  return Chip(
                    label: Text('${entry.key} → ${entry.value}'),
                    backgroundColor: Colors.green[50],
                  );
                }
                return Container();
              }).where((chip) => chip != Container()).toList(),
            ),

            if (_columnMapping.values.where((v) => v.isEmpty).isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Text(
                    'Colonne non mappate: ${_availableDbColumns.where((col) => _columnMapping[col] == null || _columnMapping[col]!.isEmpty).join(', ')}',
                    style: const TextStyle(fontSize: 11, color: Colors.orange),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // Widget per mappatura manuale colonne
  Widget _buildColumnMapping() {
    if (!_isPreviewLoaded) return Container();

    return Card(
      elevation: 3,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'MAPPATURA COLONNE',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 5),
            const Text(
              'Associa ogni colonna del database a una colonna del CSV:',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 15),

            // Lista colonne da mappare
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _availableDbColumns.length,
              itemBuilder: (context, index) {
                final dbColumn = _availableDbColumns[index];
                final currentMapping = _columnMapping[dbColumn] ?? '';
                final isRequired = ['titolo', 'volume', 'NumPag', 'PercResto'].contains(dbColumn);

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: isRequired ? Colors.orange[50] : Colors.grey[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: currentMapping.isEmpty && isRequired ? Colors.red : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dbColumn,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isRequired ? Colors.orange[800] : Colors.grey[700],
                              ),
                            ),
                            if (isRequired)
                              const Text(
                                '(obbligatorio)',
                                style: TextStyle(fontSize: 10, color: Colors.red),
                              ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward, size: 16, color: Colors.grey),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<String>(
                          value: currentMapping.isNotEmpty ? currentMapping : null,
                          decoration: InputDecoration(
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            hintText: 'Seleziona colonna CSV',
                            hintStyle: const TextStyle(fontSize: 12),
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: '',
                              child: Text('-- Non mappare --', style: TextStyle(fontSize: 12)),
                            ),
                            ..._csvHeaders.map((csvHeader) {
                              return DropdownMenuItem<String>(
                                value: csvHeader,
                                child: Text(csvHeader, style: const TextStyle(fontSize: 12)),
                              );
                            }).toList(),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _columnMapping[dbColumn] = value ?? '';
                            });
                          },
                          isExpanded: true,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 15),
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: _autoMapColumns,
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('Auto-mappa'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _resetColumnMapping,
                  icon: const Icon(Icons.restart_alt, size: 16),
                  label: const Text('Reset'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Widget per opzioni di importazione
  Widget _buildImportOptions() {
    return Card(
      elevation: 3,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'OPZIONI DI IMPORT',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 10),

            // Modalità import
            const Text('Modalità import:', style: TextStyle(fontWeight: FontWeight.bold)),
            Row(
              children: [
                Expanded(
                  child: RadioListTile<String>(
                    title: const Text('Semplice', style: TextStyle(fontSize: 13)),
                    subtitle: const Text('Importa come singoli record', style: TextStyle(fontSize: 11)),
                    value: 'simple',
                    groupValue: _importMode,
                    onChanged: (value) {
                      setState(() {
                        _importMode = value!;
                      });
                    },
                  ),
                ),
                Expanded(
                  child: RadioListTile<String>(
                    title: const Text('Avanzata', style: TextStyle(fontSize: 13)),
                    subtitle: const Text('Gestisce volumi e gerarchia', style: TextStyle(fontSize: 11)),
                    value: 'advanced',
                    groupValue: _importMode,
                    onChanged: (value) {
                      setState(() {
                        _importMode = value!;
                      });
                    },
                  ),
                ),
              ],
            ),

            if (_importMode == 'advanced') ...[
              const Divider(),
              const SizedBox(height: 10),

              SwitchListTile(
                title: const Text('Deduplica volumi', style: TextStyle(fontSize: 13)),
                subtitle: const Text('Evita volumi duplicati con stesso nome', style: TextStyle(fontSize: 11)),
                value: _deduplicateVolumes,
                onChanged: (value) {
                  setState(() {
                    _deduplicateVolumes = value;
                  });
                },
              ),

              if (_deduplicateVolumes) ...[
                const SizedBox(height: 10),
                const Text('Strategia deduplicazione:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),

                RadioListTile<String>(
                  title: const Text('Mantieni più recente', style: TextStyle(fontSize: 12)),
                  subtitle: const Text('Tiene il record con ID più alto', style: TextStyle(fontSize: 10)),
                  value: 'keep_latest',
                  groupValue: _duplicateResolution,
                  onChanged: (value) {
                    setState(() {
                      _duplicateResolution = value!;
                    });
                  },
                ),

                RadioListTile<String>(
                  title: const Text('Mantieni più completo', style: TextStyle(fontSize: 12)),
                  subtitle: const Text('Tiene il record con più dati', style: TextStyle(fontSize: 10)),
                  value: 'keep_most_complete',
                  groupValue: _duplicateResolution,
                  onChanged: (value) {
                    setState(() {
                      _duplicateResolution = value!;
                    });
                  },
                ),

                RadioListTile<String>(
                  title: const Text('Unisci dati', style: TextStyle(fontSize: 12)),
                  subtitle: const Text('Mantiene principale e copia dati mancanti', style: TextStyle(fontSize: 10)),
                  value: 'merge',
                  groupValue: _duplicateResolution,
                  onChanged: (value) {
                    setState(() {
                      _duplicateResolution = value!;
                    });
                  },
                ),
              ],

              SwitchListTile(
                title: const Text('Crea volumi mancanti', style: TextStyle(fontSize: 13)),
                subtitle: const Text('Crea record volume se non presenti', style: TextStyle(fontSize: 11)),
                value: _createMissingVolumes,
                onChanged: (value) {
                  setState(() {
                    _createMissingVolumes = value;
                  });
                },
              ),

              SwitchListTile(
                title: const Text('Mantieni record esistenti', style: TextStyle(fontSize: 13)),
                subtitle: const Text('Non sovrascrive record già presenti', style: TextStyle(fontSize: 11)),
                value: _preserveExisting,
                onChanged: (value) {
                  setState(() {
                    _preserveExisting = value;
                  });
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFileInfo() {
    if (_selectedFilePath == null) return Container();

    final fileName = _selectedTempFile != null
        ? p.basename(_selectedTempFile!)
        : _selectedFilePath != null
        ? p.basename(_selectedFilePath!)
        : 'Nessun file';

    return Card(
      color: Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'File selezionato:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  _selectedTempFile != null ? Icons.cached : Icons.file_open,
                  color: Colors.blue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    fileName,
                    style: const TextStyle(fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (_selectedTempFile != null)
                  Chip(
                    label: const Text('Cache', style: TextStyle(color: Colors.white, fontSize: 10)),
                    backgroundColor: Colors.orange,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (_selectedFilePath != null)
              Text(
                'Percorso: ${_selectedFilePath!.substring(0, _selectedFilePath!.length > 50 ? 50 : _selectedFilePath!.length)}...',
                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCacheInfo() {
    if (_tempCsvFiles.isEmpty) return Container();

    return Card(
      color: Colors.green[50],
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.info, size: 16, color: Colors.green),
                SizedBox(width: 8),
                Text(
                  'File disponibili nella cache:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._tempCsvFiles.take(2).map((file) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.0),
                child: Text(
                  '• ${file['name']} (${file['sizeFormatted']})',
                  style: const TextStyle(fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            if (_tempCsvFiles.length > 2)
              Text(
                '... e altri ${_tempCsvFiles.length - 2} file',
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic),
              ),
          ],
        ),
      ),
    );
  }

  // Widget per progresso importazione
  Widget _buildImportProgress() {
    if (!_isImporting || _totalToImport == 0) return Container();

    final percent = (_currentImportProgress / _totalToImport * 100).clamp(0, 100).toInt();

    return Card(
      color: Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'IMPORTAZIONE IN CORSO',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: _currentImportProgress / _totalToImport,
              backgroundColor: Colors.blue[100],
              color: Colors.orange,
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Progresso: $_currentImportProgress/$_totalToImport',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  '$percent%',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ],
            ),
            if (_currentImportProgress > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  'Rimangono circa ${((_totalToImport - _currentImportProgress) / 100).ceil() * 10} secondi...',
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Importa da CSV'),
        backgroundColor: Colors.orange[700],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadTempCsvFiles();
              _showSnackBar('Lista cache aggiornata');
            },
            tooltip: 'Aggiorna cache',
          ),
        ],
      ),
      body: Stack(
        children: [
          Image.asset(
            'assets/images/FabbricaPerImpostazioni.jpg',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
          Container(color: Colors.black.withOpacity(0.3)),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Sezione 1: Selezione file
                  Card(
                    elevation: 8,
                    color: Colors.white.withOpacity(0.95),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(Icons.file_upload, size: 50, color: Colors.orange),
                          const SizedBox(height: 10),
                          const Text(
                            'CONFIGURAZIONE IMPORTAZIONE CSV',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const Divider(height: 30),

                          const Text('1. Seleziona il file CSV:', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),

                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _pickFile,
                                  icon: const Icon(Icons.folder_open),
                                  label: const Text('Sfoglia...'),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _pickFileFromCache,
                                  icon: const Icon(Icons.cached),
                                  label: const Text('Cache'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.orange[800],
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 15),

                          if (_selectedFilePath != null) _buildFileInfo(),
                          const SizedBox(height: 15),
                          if (_tempCsvFiles.isNotEmpty) _buildCacheInfo(),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Sezione 2: Progresso importazione (se in corso)
                  if (_isImporting) ...[
                    _buildImportProgress(),
                    const SizedBox(height: 16),
                  ],

                  // Sezione 3: Anteprima CSV (se caricato)
                  if (_isPreviewLoaded) ...[
                    _buildCsvPreview(),
                    const SizedBox(height: 16),
                  ],

                  // Sezione 4: Mappatura colonne (se caricato)
                  if (_isPreviewLoaded) ...[
                    _buildColumnMapping(),
                    const SizedBox(height: 16),
                  ],

                  // Sezione 5: Opzioni di import
                  _buildImportOptions(),
                  const SizedBox(height: 16),

                  // Sezione 6: Catalogo di destinazione
                  Card(
                    elevation: 3,
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CATALOGO DI DESTINAZIONE',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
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

                              return DropdownMenuItem<String>(
                                value: nomeFileDb,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(nomeCatalogo, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    Text('$nomeFileDb (${conteggioBrani} brani)',
                                        style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (val) => setState(() => _selectedCatalogDbName = val),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Sezione 7: Pulsante importa
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: (_isLoading || _isImporting) ? null :
                      (_importMode == 'advanced' ? _importFileAdvanced : _importFileSimple),
                      icon: _isImporting
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                          : const Icon(Icons.cloud_upload),
                      label: Text(
                        _isImporting ? 'IMPORTAZIONE IN CORSO...' :
                        _importMode == 'advanced' ? 'AVVIA IMPORT AVANZATO' : 'AVVIA IMPORT SEMPLICE',
                        style: const TextStyle(fontSize: 16),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _importMode == 'advanced' ? Colors.orange[800] : Colors.blue[700],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),

          // Overlay caricamento
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.orange),
                    SizedBox(height: 20),
                    Text(
                      'Caricamento anteprima...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}