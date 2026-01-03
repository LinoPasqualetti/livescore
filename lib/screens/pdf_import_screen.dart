// lib/screens/pdf_import_screen.dart
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/pdf_catalog_service.dart';
import '../widgets/import_progress_widget.dart';

class PdfImportScreen extends StatefulWidget {
  final String? initialSport;
  final ImportType? initialImportType;

  const PdfImportScreen({
    Key? key,
    this.initialSport,
    this.initialImportType,
  }) : super(key: key);

  @override
  _PdfImportScreenState createState() => _PdfImportScreenState();
}

class _PdfImportScreenState extends State<PdfImportScreen> {
  final PdfCatalogService _importService = PdfCatalogService();

  ImportType _selectedImportType = ImportType.MATCH_SCHEDULE;
  String _selectedSport = 'calcio';
  String? _selectedLeague;
  String? _selectedSeason;

  bool _isImporting = false;
  double _importProgress = 0.0;
  String _currentStatus = '';

  List<File> _selectedFiles = [];
  List<ImportResult> _importResults = [];

  final List<String> _sports = [
    'calcio', 'basket', 'tennis', 'rugby', 'formula1',
    'pallavolo', 'baseball', 'hockey', 'cricket', 'golf'
  ];

  final Map<ImportType, String> _importTypeLabels = {
    ImportType.MATCH_SCHEDULE: '🎯 Programma Partite',
    ImportType.RESULTS: '📊 Risultati',
    ImportType.STANDINGS: '📈 Classifiche',
    ImportType.PLAYER_STATS: '👤 Statistiche Giocatori',
    ImportType.CATALOG: '📋 Catalogo Completo',
  };

  @override
  void initState() {
    super.initState();

    if (widget.initialSport != null) {
      _selectedSport = widget.initialSport!;
    }

    if (widget.initialImportType != null) {
      _selectedImportType = widget.initialImportType!;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('📄 Importa da PDF'),
        actions: [
          if (_selectedFiles.isNotEmpty && !_isImporting)
            IconButton(
              icon: const Icon(Icons.upload),
              onPressed: _startImport,
              tooltip: 'Avvia Importazione',
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Controlli di selezione
            _buildImportControls(),

            const SizedBox(height: 20),

            // File selezionati
            _buildSelectedFiles(),

            const SizedBox(height: 20),

            // Progresso importazione
            if (_isImporting) _buildImportProgress(),

            // Risultati importazione
            if (_importResults.isNotEmpty) _buildImportResults(),

            // Pulsante selezione file
            if (!_isImporting && _selectedFiles.isEmpty)
              _buildFileSelectionButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildImportControls() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Configura Importazione',
              style: Theme.of(context).textTheme.titleLarge,
            ),

            const SizedBox(height: 16),

            // Tipo importazione
            DropdownButtonFormField<ImportType>(
              value: _selectedImportType,
              decoration: const InputDecoration(
                labelText: 'Tipo di Importazione',
                prefixIcon: Icon(Icons.category),
              ),
              items: _importTypeLabels.entries.map((entry) {
                return DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value),
                );
              }).toList(),
              onChanged: _isImporting
                  ? null
                  : (value) {
                if (value != null) {
                  setState(() => _selectedImportType = value);
                }
              },
            ),

            const SizedBox(height: 16),

            // Sport
            DropdownButtonFormField<String>(
              value: _selectedSport,
              decoration: const InputDecoration(
                labelText: 'Sport',
                prefixIcon: Icon(Icons.sports),
              ),
              items: _sports.map((sport) {
                return DropdownMenuItem(
                  value: sport,
                  child: Text(sport.toUpperCase()),
                );
              }).toList(),
              onChanged: _isImporting
                  ? null
                  : (value) {
                if (value != null) {
                  setState(() => _selectedSport = value);
                }
              },
            ),

            const SizedBox(height: 16),

            // Campi aggiuntivi in base al tipo
            if (_selectedImportType == ImportType.MATCH_SCHEDULE)
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Campionato/Lega',
                  prefixIcon: Icon(Icons.emoji_events),
                ),
                onChanged: (value) => _selectedLeague = value,
                enabled: !_isImporting,
              ),

            if (_selectedImportType == ImportType.STANDINGS)
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Anno Stagione',
                  prefixIcon: Icon(Icons.calendar_today),
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) => _selectedSeason = value,
                enabled: !_isImporting,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedFiles() {
    if (_selectedFiles.isEmpty) return Container();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.insert_drive_file, color: Colors.blue),
                const SizedBox(width: 8),
                Text(
                  'File Selezionati (${_selectedFiles.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                if (!_isImporting)
                  IconButton(
                    icon: const Icon(Icons.clear_all),
                    onPressed: _clearSelection,
                    tooltip: 'Pulisci selezione',
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // Lista file
            SizedBox(
              height: 150,
              child: ListView.builder(
                itemCount: _selectedFiles.length,
                itemBuilder: (context, index) {
                  final file = _selectedFiles[index];
                  return ListTile(
                    leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
                    title: Text(
                      file.path.split('/').last,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${(file.lengthSync() / 1024).toStringAsFixed(1)} KB',
                    ),
                    trailing: !_isImporting
                        ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => _removeFile(index),
                    )
                        : null,
                  );
                },
              ),
            ),

            const SizedBox(height: 16),

            // Pulsanti azione
            if (!_isImporting)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Aggiungi Altri File'),
                      onPressed: _selectFiles,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.cloud_upload),
                      label: const Text('Importa Selezionati'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                      onPressed: _startImport,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportProgress() {
    return ImportProgressWidget(
      progress: _importProgress,
      status: _currentStatus,
      totalFiles: _selectedFiles.length,
      currentFile: (_importProgress * _selectedFiles.length).ceil(),
    );
  }

  Widget _buildImportResults() {
    final successful = _importResults.where((r) => r.success).length;
    final failed = _importResults.length - successful;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Risultati Importazione',
              style: Theme.of(context).textTheme.titleLarge,
            ),

            const SizedBox(height: 12),

            // Statistiche
            Row(
              children: [
                _buildResultChip(
                  '✅ $successful Riusciti',
                  Colors.green,
                ),
                const SizedBox(width: 8),
                _buildResultChip(
                  '❌ $failed Falliti',
                  Colors.red,
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Dettagli
            SizedBox(
              height: 200,
              child: ListView.builder(
                itemCount: _importResults.length,
                itemBuilder: (context, index) {
                  final result = _importResults[index];
                  return ExpansionTile(
                    leading: result.success
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : const Icon(Icons.error, color: Colors.red),
                    title: Text(
                      result.pdfFile?.path.split('/').last ?? 'File $index',
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      result.success ? 'Importato' : 'Errore',
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (result.success)
                              Text(
                                '✅ Importazione completata',
                                style: TextStyle(color: Colors.green[700]),
                              ),
                            if (!result.success)
                              Text(
                                '❌ ${result.error}',
                                style: TextStyle(color: Colors.red[700]),
                              ),
                            if (result.csvFile != null)
                              TextButton.icon(
                                icon: const Icon(Icons.download),
                                label: const Text('Scarica CSV'),
                                onPressed: () => _openCsv(result.csvFile!),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 16),

            // Pulsanti post-import
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.list),
                    label: const Text('Vedi Tutti i Dati'),
                    onPressed: _viewImportedData,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: const Text('Nuova Importazione'),
                    onPressed: _resetImport,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileSelectionButton() {
    return Card(
      child: InkWell(
        onTap: _selectFiles,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 200,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_upload,
                size: 64,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(height: 16),
              Text(
                'Trascina PDF qui o tocca per selezionare',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Supporta programmi partite, risultati, classifiche e statistiche',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultChip(String text, Color color) {
    return Chip(
      label: Text(text),
      backgroundColor: color.withOpacity(0.1),
      labelStyle: TextStyle(color: color),
      avatar: CircleAvatar(
        backgroundColor: color,
        radius: 8,
      ),
    );
  }

  // ============ METODI AZIONE ============

  Future<void> _selectFiles() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: true,
    );

    if (result != null) {
      setState(() {
        _selectedFiles.addAll(result.paths.map((path) => File(path!)).toList());
      });
    }
  }

  void _removeFile(int index) {
    setState(() {
      _selectedFiles.removeAt(index);
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedFiles.clear();
    });
  }

  Future<void> _startImport() async {
    if (_selectedFiles.isEmpty) return;

    setState(() {
      _isImporting = true;
      _importProgress = 0.0;
      _currentStatus = 'Preparazione importazione...';
    });

    final metadata = {
      'sport': _selectedSport,
      'league': _selectedLeague,
      'season': _selectedSeason,
    };

    try {
      final result = await _importService.batchImportFromPdfs(
        _selectedFiles,
        importType: _selectedImportType,
        metadata: metadata,
      );

      setState(() {
        _importResults = result.results;
        _isImporting = false;
      });

      // Mostra riepilogo
      _showImportSummary(result);

    } catch (e) {
      setState(() {
        _isImporting = false;
        _currentStatus = 'Errore durante l\'importazione';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore importazione: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showImportSummary(BatchImportResult result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Importazione Completata'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('✅ ${result.successfulImports} importazioni riuscite'),
            Text('❌ ${result.failedImports} importazioni fallite'),
            const SizedBox(height: 16),
            if (result.successfulImports > 0)
              const Text(
                'I dati sono stati importati nel catalogo LiveScore '
                    'e sono disponibili per l\'utilizzo.',
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CHIUDI'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _viewImportedData();
            },
            child: const Text('VISUALIZZA DATI'),
          ),
        ],
      ),
    );
  }

  void _viewImportedData() {
    // Naviga alla schermata dei dati importati
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ImportedDataScreen(results: _importResults),
      ),
    );
  }

  void _openCsv(File csvFile) {
    // Apri il file CSV (condivisione o visualizzazione)
    // Implementa logica di condivisione o visualizzazione
  }

  void _resetImport() {
    setState(() {
      _selectedFiles.clear();
      _importResults.clear();
      _isImporting = false;
      _importProgress = 0.0;
    });
  }
}

// Schermata per visualizzare i dati importati
class ImportedDataScreen extends StatelessWidget {
  final List<ImportResult> results;

  const ImportedDataScreen({Key? key, required this.results}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dati Importati')),
      body: ListView(
        children: [
          // Implementa la visualizzazione dei dati importati
        ],
      ),
    );
  }
}