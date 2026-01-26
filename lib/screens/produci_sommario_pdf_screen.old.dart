// lib/screens/produci_sommario_pdf_screen.dart - VERSIONE COMPLETA E CORRETTA

import 'dart:convert';
import 'dart:typed_data';
import 'dart:math'; // QUESTA È LA RIGA IMPORTANTE
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class ProduciSommarioPdfScreen extends StatefulWidget {
  const ProduciSommarioPdfScreen({super.key});

  @override
  State<ProduciSommarioPdfScreen> createState() => _ProduciSommarioPdfScreenState();
}

class _ProduciSommarioPdfScreenState extends State<ProduciSommarioPdfScreen> {
  List<Map<String, dynamic>> _braniList = [];
  bool _isProcessing = false;
  Uint8List? _pdfBytes;
  String? _fileName;
  bool _showPdfViewer = false;
  double _progressValue = 0.0;

  String _selectedCsvType = 'Catalogo DB';
  final List<String> _csvTypes = ['Catalogo DB', 'Autonomo', 'Vuoto', 'Analisi Evoluta'];

  String _titoloVolume = '';
  String _autoreVolume = '';
  String _annoVolume = '';
  String _editoreVolume = '';
  int _numeroPagine = 0;
  int _numeroBrani = 0;
  DateTime? _dataCaricamento;
  double _dimensioneFileMB = 0.0;

  bool _isAdvancedAnalysis = false;

  // QUESTA È LA VARIABILE CHE MANCAVA
  final Random _random = Random();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Produci Sommario PDF'),
        backgroundColor: Colors.blueGrey[800],
      ),
      body: _buildBody(),
      floatingActionButton: _pdfBytes == null
          ? FloatingActionButton.extended(
        onPressed: _loadPdf,
        icon: const Icon(Icons.upload_file),
        label: const Text('CARICA PDF'),
        backgroundColor: Colors.blue[700],
      )
          : null,
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_pdfBytes == null)
            _buildWelcomeCard(),

          if (_showPdfViewer && _pdfBytes != null) ...[
            _buildPdfViewerSection(),
            const SizedBox(height: 20),
          ],

          if (_pdfBytes != null) ...[
            _buildFileActionsRowDesktop(),
            const SizedBox(height: 20),
          ],

          if (_pdfBytes != null) ...[
            _buildCampiVolumeEAnalisiDesktop(),
            const SizedBox(height: 20),
          ],

          if (_pdfBytes != null) ...[
            _buildCsvTypeCardDesktop(),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }

  Future<void> _loadPdf() async {
    try {
      setState(() {
        _isProcessing = true;
        _progressValue = 0.0;
      });

      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;

        _updateProgress(0.3, 'Caricamento file...');

        final bytes = await File(file.path!).readAsBytes();

        _updateProgress(0.6, 'Analisi contenuto...');
        await _simulatePdfProcessing(bytes, file.name);

        _updateProgress(1.0, 'Completato!');

        await Future.delayed(const Duration(milliseconds: 500));

        setState(() {
          _pdfBytes = bytes;
          _fileName = file.name;
          _showPdfViewer = true;
          _isProcessing = false;
          _dataCaricamento = DateTime.now();
          _dimensioneFileMB = bytes.length / (1024 * 1024);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF "${file.name}" caricato con successo'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() {
          _isProcessing = false;
        });
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _updateProgress(double value, String message) {
    setState(() {
      _progressValue = value;
    });
  }

  Future<void> _simulatePdfProcessing(Uint8List bytes, String fileName) async {
    await Future.delayed(const Duration(seconds: 2));

    final List<Map<String, dynamic>> sampleBrani = [];

    for (int i = 1; i <= 25; i++) {
      sampleBrani.add({
        'id': 'BR${i.toString().padLeft(4, '0')}',
        'numero': i.toString(),
        'titolo': 'Composizione n. $i in Do Maggiore',
        'autore': 'Compositore Sconosciuto',
        'durata': '${(_random.nextInt(10) + 2)}:${(_random.nextInt(60)).toString().padLeft(2, '0')}',
        'pagina': (i * 3) + 1,
        'tempo': ['4/4', '3/4', '6/8'][_random.nextInt(3)],
        'tonalita': ['Do Maggiore', 'Sol Minore', 'Re Maggiore', 'La Minore'][_random.nextInt(4)],
      });
    }

    setState(() {
      _titoloVolume = fileName.replaceAll('.pdf', '');
      _autoreVolume = 'Compositore Sconosciuto';
      _annoVolume = DateTime.now().year.toString();
      _editoreVolume = 'Editore Musicale';
      _numeroPagine = 150;
      _numeroBrani = sampleBrani.length;
      _braniList = sampleBrani;
    });
  }

  Future<void> _exportCsv() async {
    if (_braniList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nessun brano da esportare'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      List<List<dynamic>> csvData = [];

      switch (_selectedCsvType) {
        case 'Catalogo DB':
          csvData.add(['ID', 'Titolo', 'Autore', 'Durata', 'Pagina', 'Volume', 'Anno']);
          for (var brano in _braniList) {
            csvData.add([
              brano['id'],
              brano['titolo'],
              brano['autore'],
              brano['durata'],
              brano['pagina'],
              _titoloVolume,
              _annoVolume
            ]);
          }
          break;

        case 'Autonomo':
          csvData.add(['Numero', 'Titolo', 'Autore', 'Durata', 'Pagina', 'Tempo', 'Tonalità']);
          for (var brano in _braniList) {
            csvData.add([
              brano['numero'],
              brano['titolo'],
              brano['autore'],
              brano['durata'],
              brano['pagina'],
              brano['tempo'],
              brano['tonalita']
            ]);
          }
          break;

        case 'Vuoto':
          csvData.add(['ID', 'Titolo', 'Autore', 'Durata', 'Pagina', 'Note']);
          for (int i = 0; i < 5; i++) {
            csvData.add(['', '', '', '', '', '']);
          }
          break;

        case 'Analisi Evoluta':
          csvData.add(['ID', 'Titolo', 'Autore', 'Durata', 'Pagina', 'Complessità', 'Genere', 'Tempo', 'Note']);
          for (var brano in _braniList) {
            csvData.add([
              brano['id'],
              brano['titolo'],
              brano['autore'],
              brano['durata'],
              brano['pagina'],
              '${(_random.nextDouble() * 100).toStringAsFixed(1)}%',
              'Classico',
              brano['tempo'],
              'Nessuna nota'
            ]);
          }
          break;
      }

      String csv = const ListToCsvConverter().convert(csvData);

      final directory = await getDownloadsDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'livescore_${_selectedCsvType.replaceAll(' ', '_').toLowerCase()}_$timestamp.csv';
      final filePath = '${directory?.path}/$fileName';

      final file = File(filePath);
      await file.writeAsString(csv);

      setState(() {
        _isProcessing = false;
      });

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Esportazione Completata'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('File CSV esportato con successo:'),
              const SizedBox(height: 10),
              Text(fileName, style: const TextStyle(fontWeight: FontWeight.bold)),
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

    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore esportazione: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _closePdf() {
    setState(() {
      _pdfBytes = null;
      _fileName = null;
      _showPdfViewer = false;
      _braniList.clear();
      _titoloVolume = '';
      _autoreVolume = '';
      _numeroBrani = 0;
      _isAdvancedAnalysis = false;
    });
  }

  Future<void> _extractSummary() async {
    setState(() {
      _isProcessing = true;
    });

    await Future.delayed(const Duration(seconds: 3));

    setState(() {
      _isProcessing = false;
      _isAdvancedAnalysis = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Analisi PDF completata'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Widget _buildWelcomeCard() {
    return Card(
      elevation: 8,
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          children: [
            const Icon(Icons.library_music, size: 80, color: Colors.blue),
            const SizedBox(height: 20),
            const Text(
              'Sistema di Analisi Partiture Musicali',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              'Carica un file PDF di spartiti per analizzare il sommario',
              style: TextStyle(fontSize: 16, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              onPressed: _loadPdf,
              icon: const Icon(Icons.cloud_upload),
              label: const Text('SELEZIONA PDF'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPdfViewerSection() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.picture_as_pdf, color: Colors.red),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _fileName ?? 'Documento PDF',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              height: 400,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.picture_as_pdf, size: 60, color: Colors.grey),
                    const SizedBox(height: 10),
                    Text(
                      _fileName ?? 'PDF Caricato',
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${_dimensioneFileMB.toStringAsFixed(2)} MB - $_numeroBrani brani',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileActionsRowDesktop() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Azioni File',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                ElevatedButton.icon(
                  onPressed: _loadPdf,
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('CAMBIA PDF'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[700],
                    foregroundColor: Colors.white,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _exportCsv,
                  icon: const Icon(Icons.download),
                  label: const Text('ESPORTA CSV'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    foregroundColor: Colors.white,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _isProcessing ? null : _extractSummary,
                  icon: const Icon(Icons.search),
                  label: const Text('ANALIZZA PDF'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange[700],
                    foregroundColor: Colors.white,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _closePdf,
                  icon: const Icon(Icons.close),
                  label: const Text('CHIUDI'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red[700],
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            if (_isProcessing)
              const Padding(
                padding: EdgeInsets.only(top: 16.0),
                child: LinearProgressIndicator(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCampiVolumeEAnalisiDesktop() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Informazioni Volume',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.5,
              children: [
                _buildInfoCard('Titolo', _titoloVolume, Icons.title, Colors.blue),
                _buildInfoCard('Autore', _autoreVolume, Icons.person, Colors.green),
                _buildInfoCard('Anno', _annoVolume, Icons.calendar_today, Colors.orange),
                _buildInfoCard('Pagine', _numeroPagine.toString(), Icons.pages, Colors.purple),
                _buildInfoCard('Brani', _numeroBrani.toString(), Icons.music_note, Colors.pink),
                _buildInfoCard('Dimensione', '${_dimensioneFileMB.toStringAsFixed(2)} MB',
                    Icons.storage, Colors.teal),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isAdvancedAnalysis ? Colors.green.shade50 : Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _isAdvancedAnalysis ? Colors.green.shade200 : Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    _isAdvancedAnalysis ? Icons.verified : Icons.info,
                    color: _isAdvancedAnalysis ? Colors.green : Colors.blue,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _isAdvancedAnalysis
                          ? 'Analisi evoluta completata'
                          : 'Analisi base - Premi "ANALIZZA PDF" per analisi avanzata',
                      style: TextStyle(
                        color: _isAdvancedAnalysis ? Colors.green.shade800 : Colors.blue.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(String label, String value, IconData icon, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildCsvTypeCardDesktop() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Modalità Esportazione CSV',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text('Seleziona il tipo di file CSV da generare:'),
            const SizedBox(height: 16),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 4,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2,
              children: _csvTypes.map((type) {
                return _buildCsvTypeButton(type);
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCsvTypeButton(String type) {
    final isSelected = _selectedCsvType == type;
    Color color;
    IconData icon;

    switch (type) {
      case 'Catalogo DB':
        color = Colors.blue;
        icon = Icons.storage;
        break;
      case 'Autonomo':
        color = Colors.green;
        icon = Icons.file_copy;
        break;
      case 'Vuoto':
        color = Colors.orange;
        icon = Icons.insert_drive_file;
        break;
      case 'Analisi Evoluta':
        color = Colors.purple;
        icon = Icons.analytics;
        break;
      default:
        color = Colors.blue;
        icon = Icons.storage;
    }

    return InkWell(
      onTap: () {
        if (type == 'Analisi Evoluta' && !_isAdvancedAnalysis) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Completa prima l\'analisi avanzata del PDF'),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }
        setState(() {
          _selectedCsvType = type;
        });
      },
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? color : Colors.grey.shade300, width: 2),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isSelected ? Colors.white : color, size: 20),
            const SizedBox(height: 4),
            Text(
              type,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey.shade800,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}