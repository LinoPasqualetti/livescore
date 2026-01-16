// lib/screens/produci_sommario_pdf_screen.dart - VERSIONE CON DATI DAL DATABASE
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../services/pdf_real_extractor_windows.dart';
import '../services/database_service.dart';
import 'package:dropdown_button2/dropdown_button2.dart';

class ProduciSommarioPdfScreen extends StatefulWidget {
  const ProduciSommarioPdfScreen({super.key});

  @override
  State<ProduciSommarioPdfScreen> createState() => _ProduciSommarioPdfScreenState();
}

class _ProduciSommarioPdfScreenState extends State<ProduciSommarioPdfScreen> {
  bool _isProcessing = false;
  String _status = 'Pronto';
  File? _selectedPdf;
  File? _generatedCsv;
  List<Map<String, dynamic>> _extractedData = [];
  String _csvMode = 'autonomo';

  final PdfViewerController _pdfViewerController = PdfViewerController();
  int _currentPdfPage = 1;
  bool _showPdfViewer = true;
  bool _isPdfExpanded = false;

  // Controllori per i campi di testo
  final TextEditingController _autoreController = TextEditingController();
  final TextEditingController _strumentoController = TextEditingController();
  final TextEditingController _archivioController = TextEditingController();

  // Liste per i dropdown (INIZIALMENTE VUOTE - SARANNO CARICATE DAL DB)
  List<String> _autoriOptions = [];
  List<String> _strumentiOptions = [];
  List<String> _archivioOptions = [];

  // Riferimento al database service
  final DatabaseService _databaseService = DatabaseService();

  @override
  void initState() {
    super.initState();
    // Carica i dati dal database all'avvio
    _loadDropdownData();
  }

  @override
  void dispose() {
    _autoreController.dispose();
    _strumentoController.dispose();
    _archivioController.dispose();
    super.dispose();
  }

  // METODO PER CARICARE DATI DAL DATABASE
  Future<void> _loadDropdownData() async {
    try {
      setState(() => _isProcessing = true);
      _status = 'Caricamento dati dal database...';

      debugPrint('📥 Caricamento liste dropdown dal database...');

      // CARICA AUTORI DAL DATABASE
      _autoriOptions = await _databaseService.getDistinctAutori();
      if (_autoriOptions.isEmpty) {
        _autoriOptions = ['Nessun autore nel database'];
      } else {
        _autoriOptions.insert(0, 'Seleziona autore');
      }

      // CARICA STRUMENTI DAL DATABASE
      _strumentiOptions = await _databaseService.getDistinctStrumenti();
      if (_strumentiOptions.isEmpty) {
        _strumentiOptions = ['Nessuno strumento nel database'];
      } else {
        _strumentiOptions.insert(0, 'Seleziona strumento');
      }

      // CARICA ARCHIVI/COLLEZIONI DAL DATABASE
      _archivioOptions = await _databaseService.getDistinctArchivi();
      if (_archivioOptions.isEmpty) {
        _archivioOptions = ['Nessun archivio nel database'];
      } else {
        _archivioOptions.insert(0, 'Seleziona archivio');
      }

      setState(() {
        _status = 'Pronto';
        _isProcessing = false;
      });

      debugPrint('✅ Dati caricati dal database:');
      debugPrint('  - Autori: ${_autoriOptions.length} opzioni');
      debugPrint('  - Strumenti: ${_strumentiOptions.length} opzioni');
      debugPrint('  - Archivi: ${_archivioOptions.length} opzioni');

    } catch (e) {
      debugPrint('❌ Errore caricamento dati dal database: $e');
      setState(() {
        _status = 'Errore caricamento dati dal database';
        _isProcessing = false;

        // Fallback a valori di esempio se il database non risponde
        _autoriOptions = ['Seleziona autore', 'Anonimo', 'Bach J.S.', 'Mozart W.A.'];
        _strumentiOptions = ['Seleziona strumento', 'Pianoforte', 'Violino', 'Chitarra'];
        _archivioOptions = ['Seleziona archivio', 'Archivio Centrale', 'Collezione Privata'];
      });
    }
  }

  // WIDGET DROPDOWN CON DATI DAL DATABASE
  Widget _buildSmartDropdownField({
    required String label,
    required List<String> options,
    required IconData icon,
    required Function(String) onChanged,
    String? initialValue,
  }) {
    // Controller locale per il campo di testo
    final controller = TextEditingController(text: initialValue ?? '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.grey[700],
          ),
        ),
        SizedBox(height: 4),

        Container(
          height: 40,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey[300]!),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(icon, size: 16, color: Colors.grey[600]),
              ),
              SizedBox(width: 8),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton2<String>(
                    isExpanded: true,
                    value: controller.text.isNotEmpty && options.contains(controller.text)
                        ? controller.text
                        : null,
                    items: [
                      DropdownMenuItem<String>(
                        value: null,
                        child: Text(
                          'Seleziona o digita',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                      ),
                      ...options.map((String value) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(
                            value,
                            style: TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                    ],
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        controller.text = newValue;
                        onChanged(newValue);
                        setState(() {});
                      }
                    },
                    dropdownStyleData: DropdownStyleData(
                      maxHeight: 200,
                      width: 200,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    menuItemStyleData: const MenuItemStyleData(
                      height: 40,
                    ),
                    iconStyleData: IconStyleData(
                      icon: Icon(Icons.arrow_drop_down, size: 20),
                    ),
                    dropdownSearchData: DropdownSearchData(
                      searchController: controller,
                      searchInnerWidgetHeight: 50,
                      searchInnerWidget: Container(
                        height: 50,
                        padding: const EdgeInsets.only(
                          top: 8,
                          bottom: 4,
                          right: 8,
                          left: 8,
                        ),
                        child: TextFormField(
                          controller: controller,
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            hintText: 'Cerca o digita $label...',
                            hintStyle: const TextStyle(fontSize: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                      searchMatchFn: (item, searchValue) {
                        return item.value
                            .toString()
                            .toLowerCase()
                            .contains(searchValue.toLowerCase());
                      },
                    ),
                    onMenuStateChange: (isOpen) {
                      if (!isOpen && controller.text.isNotEmpty) {
                        // Quando si chiude il dropdown, se c'è testo, lo usiamo
                        onChanged(controller.text);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // METODO PER ESPORTAZIONE CSV CON METADATI
  Future<void> _exportToCsvWithMetadata() async {
    if (_selectedPdf == null) return;

    setState(() => _isProcessing = true);
    _status = 'Esportazione CSV con metadati...';

    try {
      // Preparazione dei metadati
      final metadata = <String, String>{};

      // Controlla se i valori selezionati non sono quelli di default
      if (_autoreController.text.isNotEmpty &&
          _autoreController.text != 'Seleziona autore' &&
          _autoreController.text != 'Nessun autore nel database') {
        metadata['autore'] = _autoreController.text;
      }

      if (_strumentoController.text.isNotEmpty &&
          _strumentoController.text != 'Seleziona strumento' &&
          _strumentoController.text != 'Nessuno strumento nel database') {
        metadata['strumento'] = _strumentoController.text;
      }

      if (_archivioController.text.isNotEmpty &&
          _archivioController.text != 'Seleziona archivio' &&
          _archivioController.text != 'Nessun archivio nel database') {
        metadata['archivio'] = _archivioController.text;
      }

      // Genera il CSV in base alla modalità
      final String filename;
      final List<List<String>> csvData;

      switch (_csvMode) {
        case 'catalogo':
          filename = 'catalogo_${DateTime.now().millisecondsSinceEpoch}.csv';
          csvData = _generateCsvFromCatalog(metadata);
          break;
        case 'autonomo':
          filename = 'sommario_${DateTime.now().millisecondsSinceEpoch}.csv';
          csvData = _generateCsvAutonomo(metadata);
          break;
        case 'vuoto':
          filename = 'template_vuoto_${DateTime.now().millisecondsSinceEpoch}.csv';
          csvData = _generateCsvVuoto(metadata);
          break;
        default:
          filename = 'sommario_${DateTime.now().millisecondsSinceEpoch}.csv';
          csvData = _generateCsvAutonomo(metadata);
      }

      final dir = await getApplicationDocumentsDirectory();
      final csvPath = p.join(dir.path, filename);
      final csvString = const ListToCsvConverter().convert(csvData);
      _generatedCsv = File(csvPath);
      await _generatedCsv!.writeAsString(csvString, flush: true);

      setState(() {
        _status = 'CSV esportato con metadati';
      });

      // Mostra notifica
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CSV esportato in modalità ${_getCsvModeLabel(_csvMode)}'),
          backgroundColor: Colors.green,
        ),
      );

      // Log dei metadati
      if (metadata.isNotEmpty) {
        debugPrint('📝 Metadati inclusi nell\'esportazione:');
        metadata.forEach((key, value) {
          debugPrint('  - $key: $value');
        });
      }

    } catch (e) {
      setState(() => _status = 'Errore esportazione: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore durante l\'esportazione: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // METODI CSV AGGIORNATI CON METADATI
  List<List<String>> _generateCsvFromCatalog(Map<String, String> metadata) {
    final csvData = <List<String>>[
      ['ID_CATALOGO', 'TITOLO', 'DESCRIZIONE', 'PAGINA', 'LIVELLO',
        'CATEGORIA', 'TAGS', 'AUTORE', 'STRUMENTO', 'ARCHIVIO',
        'DATA_INSERIMENTO', 'STATUS', 'NOTE']
    ];

    if (_extractedData.isNotEmpty) {
      int idCounter = 1000;
      for (final item in _extractedData) {
        csvData.add([
          (idCounter++).toString(),
          item['titolo']?.toString() ?? '',
          item['descrizione']?.toString() ?? '',
          item['pagina']?.toString() ?? '',
          item['livello']?.toString() ?? '',
          'PDF_SOMMARIO',
          'pdf,analisi,sommario',
          metadata['autore'] ?? '',
          metadata['strumento'] ?? '',
          metadata['archivio'] ?? '',
          DateTime.now().toIso8601String(),
          'ATTIVO',
          'Generato dal file: ${_selectedPdf!.path.split('/').last}'
        ]);
      }
    }

    return csvData;
  }

  List<List<String>> _generateCsvAutonomo(Map<String, String> metadata) {
    final csvData = <List<String>>[
      ['Titolo', 'Pagina', 'Livello', 'Tipo', 'Autore', 'Strumento', 'Archivio', 'File Fonte', 'Data Estrazione', 'Note']
    ];

    if (_extractedData.isNotEmpty) {
      for (final item in _extractedData) {
        csvData.add([
          item['titolo']?.toString() ?? '',
          item['pagina']?.toString() ?? '',
          item['livello']?.toString() ?? '',
          item['tipo']?.toString() ?? '',
          metadata['autore'] ?? '',
          metadata['strumento'] ?? '',
          metadata['archivio'] ?? '',
          _selectedPdf!.path.split('/').last,
          DateTime.now().toIso8601String(),
          'Estratto automaticamente'
        ]);
      }
    } else {
      csvData.add([
        'Nessun dato estratto', '1', '1', 'nessuno',
        metadata['autore'] ?? '',
        metadata['strumento'] ?? '',
        metadata['archivio'] ?? '',
        _selectedPdf!.path.split('/').last,
        DateTime.now().toIso8601String(),
        'Nessuna sezione trovata nel PDF'
      ]);
    }

    return csvData;
  }

  List<List<String>> _generateCsvVuoto(Map<String, String> metadata) {
    return [
      ['SEZIONE', 'TITOLO', 'PAGINA_INIZIO', 'PAGINA_FINE', 'LIVELLO',
        'AUTORE', 'STRUMENTO', 'ARCHIVIO', 'DESCRIZIONE', 'NOTE'],
      ['1', 'Capitolo 1', '1', '10', '1',
        metadata['autore'] ?? '', metadata['strumento'] ?? '', metadata['archivio'] ?? '',
        'Inserire descrizione', ''],
      ['1.1', 'Sottocapitolo 1.1', '2', '5', '2',
        metadata['autore'] ?? '', metadata['strumento'] ?? '', metadata['archivio'] ?? '',
        'Inserire descrizione', ''],
      ['1.2', 'Sottocapitolo 1.2', '6', '10', '2',
        metadata['autore'] ?? '', metadata['strumento'] ?? '', metadata['archivio'] ?? '',
        'Inserire descrizione', ''],
      ['2', 'Capitolo 2', '11', '20', '1',
        metadata['autore'] ?? '', metadata['strumento'] ?? '', metadata['archivio'] ?? '',
        'Inserire descrizione', ''],
      ['', '', '', '', '', '', '', '', '', ''],
      ['NOTA:', 'Modificare questo template per inserire il sommario manualmente', '', '', '', '', '', '', '', ''],
      ['FILE_ORIGINE:', _selectedPdf?.path.split('/').last ?? 'N/A', '', '', '', '', '', '', '', ''],
      ['DATA_CREAZIONE:', DateTime.now().toIso8601String(), '', '', '', '', '', '', '', ''],
    ];
  }

  // ================================================================
  // RESTANTE CODICE (NON MODIFICATO)
  // ================================================================

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final isTablet = screenWidth >= 768 && screenWidth < 1024;

    return Scaffold(
      appBar: AppBar(
        title: Text('Costruzione Sommario da PDF'),
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
        actions: _selectedPdf != null
            ? [
          if (!isMobile)
            IconButton(
              icon: Icon(_isPdfExpanded ? Icons.fullscreen_exit : Icons.fullscreen),
              onPressed: () => setState(() => _isPdfExpanded = !_isPdfExpanded),
              tooltip: _isPdfExpanded ? 'Riduci PDF' : 'Espandi PDF',
            ),
          if (isMobile && _selectedPdf != null)
            IconButton(
              icon: Icon(_showPdfViewer ? Icons.list : Icons.picture_as_pdf),
              onPressed: () => setState(() => _showPdfViewer = !_showPdfViewer),
              tooltip: _showPdfViewer ? 'Mostra controlli' : 'Mostra PDF',
            ),
        ]
            : null,
      ),
      body: _selectedPdf != null
          ? _buildWithPdfViewer(isMobile, isTablet)
          : _buildWithoutPdfViewer(),
    );
  }

  Widget _buildWithoutPdfViewer() {
    return Container(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/images/SommarioVersoSpartiti.jpg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        color: Colors.black.withOpacity(0.3),
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Card(
                    elevation: 8,
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          Icon(Icons.picture_as_pdf, size: 64, color: Colors.red),
                          SizedBox(height: 16),
                          Text(
                            'Nessun PDF selezionato',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Seleziona un file PDF per iniziare l\'analisi',
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: _selectPdfFile,
                            icon: Icon(Icons.attach_file),
                            label: Text('SELEZIONA PDF'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                              minimumSize: Size(250, 50),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWithPdfViewer(bool isMobile, bool isTablet) {
    if (isMobile) {
      return Column(
        children: [
          if (_showPdfViewer) _buildMobilePdfViewer(),
          if (!_showPdfViewer) _buildMobileControls(),
        ],
      );
    } else {
      return Row(
        children: [
          Expanded(
            flex: _isPdfExpanded ? 9 : 5,
            child: _buildPdfViewerSection(),
          ),
          Expanded(
            flex: _isPdfExpanded ? 3 : 7,
            child: _buildRightPanel(),
          ),
        ],
      );
    }
  }

  Widget _buildPdfViewerSection() {
    return Container(
      color: Colors.grey[900],
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            color: Colors.grey[800],
            child: Row(
              children: [
                Icon(Icons.picture_as_pdf, color: Colors.white, size: 18),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _selectedPdf!.path.split('/').last,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  onPressed: () => _pdfViewerController.previousPage(),
                  icon: Icon(Icons.chevron_left, color: Colors.white, size: 22),
                  tooltip: 'Pagina precedente',
                  padding: EdgeInsets.all(4),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey[700],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Pag. $_currentPdfPage',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                IconButton(
                  onPressed: () => _pdfViewerController.nextPage(),
                  icon: Icon(Icons.chevron_right, color: Colors.white, size: 22),
                  tooltip: 'Pagina successiva',
                  padding: EdgeInsets.all(4),
                ),
                IconButton(
                  onPressed: () => setState(() => _isPdfExpanded = !_isPdfExpanded),
                  icon: Icon(
                    _isPdfExpanded ? Icons.fullscreen_exit : Icons.fullscreen,
                    color: Colors.white,
                    size: 20,
                  ),
                  tooltip: _isPdfExpanded ? 'Riduci PDF' : 'Espandi PDF',
                  padding: EdgeInsets.all(4),
                ),
              ],
            ),
          ),
          Expanded(
            child: SfPdfViewer.file(
              _selectedPdf!,
              controller: _pdfViewerController,
              pageLayoutMode: PdfPageLayoutMode.single,
              scrollDirection: PdfScrollDirection.vertical,
              enableTextSelection: true,
              onPageChanged: (PdfPageChangedDetails details) {
                setState(() => _currentPdfPage = details.newPageNumber);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightPanel() {
    return Container(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/images/SommarioVersoSpartiti.jpg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        color: Colors.white.withOpacity(0.95),
        child: Column(
          children: [
            // INFORMAZIONI FILE PDF + CAMPI IN RIGA
            Card(
              margin: EdgeInsets.all(12),
              elevation: 3,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Titolo e percorso
                    Row(
                      children: [
                        Icon(Icons.info, color: Colors.blue, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'File PDF Selezionato',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                _selectedPdf!.path,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey[600],
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 2,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: 16),

                    // TRE CAMPI IN UNA SOLA RIGA CON DROPDOWN INTELLIGENTI
                    Text(
                      'Metadati:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[700],
                      ),
                    ),
                    SizedBox(height: 8),

                    Row(
                      children: [
                        // AUTORE
                        Expanded(
                          child: _buildSmartDropdownField(
                            label: 'Autore',
                            options: _autoriOptions,
                            icon: Icons.person,
                            initialValue: _autoreController.text,
                            onChanged: (value) {
                              _autoreController.text = value;
                              if (value.isNotEmpty) {
                                setState(() {
                                  _status = 'Autore selezionato: $value';
                                });
                              }
                            },
                          ),
                        ),
                        SizedBox(width: 12),

                        // STRUMENTO
                        Expanded(
                          child: _buildSmartDropdownField(
                            label: 'Strumento',
                            options: _strumentiOptions,
                            icon: Icons.music_note,
                            initialValue: _strumentoController.text,
                            onChanged: (value) {
                              _strumentoController.text = value;
                              if (value.isNotEmpty) {
                                setState(() {
                                  _status = 'Strumento selezionato: $value';
                                });
                              }
                            },
                          ),
                        ),
                        SizedBox(width: 12),

                        // ARCHIVIO PROVENIENZA
                        Expanded(
                          child: _buildSmartDropdownField(
                            label: 'Archivio',
                            options: _archivioOptions,
                            icon: Icons.archive,
                            initialValue: _archivioController.text,
                            onChanged: (value) {
                              _archivioController.text = value;
                              if (value.isNotEmpty) {
                                setState(() {
                                  _status = 'Archivio selezionato: $value';
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),

                    // MOSTRA I VALORI SELEZIONATI/DIGITATI
                    if (_autoreController.text.isNotEmpty ||
                        _strumentoController.text.isNotEmpty ||
                        _archivioController.text.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Container(
                          padding: EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.grey[200]!),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Valori selezionati:',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey[600],
                                ),
                              ),
                              SizedBox(height: 4),
                              if (_autoreController.text.isNotEmpty)
                                Text('• Autore: ${_autoreController.text}',
                                    style: TextStyle(fontSize: 11)),
                              if (_strumentoController.text.isNotEmpty)
                                Text('• Strumento: ${_strumentoController.text}',
                                    style: TextStyle(fontSize: 11)),
                              if (_archivioController.text.isNotEmpty)
                                Text('• Archivio: ${_archivioController.text}',
                                    style: TextStyle(fontSize: 11)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // CONTROLLI PRINCIPALI
            Card(
              margin: EdgeInsets.fromLTRB(12, 0, 12, 12),
              elevation: 3,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    // PRIMA RIGA: ESPORTA PDF, CAMBIA PDF, CHIUDI PDF
                    Row(
                      children: [
                        // ESPORTA PDF
                        Expanded(
                          child: _buildControlButton(
                            icon: Icons.file_download,
                            label: 'ESPORTA PDF',
                            color: Colors.green[700]!,
                            onPressed: _isProcessing ? null : _exportToCsvWithMetadata,
                          ),
                        ),
                        SizedBox(width: 8),

                        // CAMBIA PDF
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isProcessing ? null : _selectPdfFile,
                            icon: Icon(Icons.attach_file, size: 16),
                            label: Text('CAMBIA PDF'),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        SizedBox(width: 8),

                        // CHIUDI PDF
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isProcessing ? null : _clearSelection,
                            icon: Icon(Icons.close, size: 16),
                            label: Text('CHIUDI PDF'),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: 16),

                    // SECONDA RIGA: CATALOGO DB, AUTONOMO, VUOTO, ANALIZZA PDF
                    Row(
                      children: [
                        // CATALOGO DB
                        Expanded(
                          child: _buildModeButton(
                            icon: Icons.storage,
                            label: 'CATALOGO DB',
                            mode: 'catalogo',
                            color: Colors.blue,
                          ),
                        ),
                        SizedBox(width: 8),

                        // AUTONOMO
                        Expanded(
                          child: _buildModeButton(
                            icon: Icons.analytics,
                            label: 'AUTONOMO',
                            mode: 'autonomo',
                            color: Colors.green,
                          ),
                        ),
                        SizedBox(width: 8),

                        // VUOTO
                        Expanded(
                          child: _buildModeButton(
                            icon: Icons.edit,
                            label: 'VUOTO',
                            mode: 'vuoto',
                            color: Colors.orange,
                          ),
                        ),
                        SizedBox(width: 8),

                        // ANALIZZA PDF
                        Expanded(
                          child: _buildControlButton(
                            icon: Icons.search,
                            label: 'ANALIZZA PDF',
                            color: Colors.orange[700]!,
                            onPressed: _isProcessing ? null : _extractSummary,
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: 16),

                    // STATO (senza Expanded, più compatto)
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Row(
                        children: [
                          if (_isProcessing)
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            Icon(
                              Icons.info,
                              size: 18,
                              color: _status.contains('Errore') ? Colors.red : Colors.blue,
                            ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _status,
                              style: TextStyle(
                                fontSize: 13,
                                color: _status.contains('Errore') ? Colors.red : Colors.grey[700],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // LISTA RISULTATI
            Expanded(
              child: _buildResultsList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        style: TextStyle(fontSize: 11),
        textAlign: TextAlign.center,
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }

  Widget _buildModeButton({
    required IconData icon,
    required String label,
    required String mode,
    required Color color,
  }) {
    final isSelected = _csvMode == mode;
    return GestureDetector(
      onTap: _isProcessing ? null : () {
        setState(() {
          _csvMode = mode;
          _status = 'Modalità: ${_getCsvModeLabel(mode)}';
        });
      },
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.15) : Colors.grey[100],
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? color : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? color : Colors.grey[600],
              size: 18,
            ),
            SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isSelected ? color : Colors.grey[700],
                fontSize: 10,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsList() {
    return Card(
      margin: EdgeInsets.fromLTRB(12, 0, 12, 12),
      elevation: 3,
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(4),
              ),
              border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Sezioni estratte',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                if (_extractedData.isNotEmpty)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getCsvModeColor(_csvMode).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_extractedData.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _getCsvModeColor(_csvMode),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: _extractedData.isNotEmpty
                ? ListView.builder(
              itemCount: _extractedData.length,
              itemBuilder: (context, index) {
                final item = _extractedData[index];
                return Container(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
                  ),
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    leading: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _getLevelColor(item['livello']),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        item['livello'].toString(),
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      item['titolo'].toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      'Pagina ${item['pagina']}',
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                    trailing: IconButton(
                      icon: Icon(Icons.open_in_browser, size: 18),
                      onPressed: () {
                        final page = int.tryParse(item['pagina'].toString());
                        if (page != null) {
                          _pdfViewerController.jumpToPage(page);
                        }
                      },
                      tooltip: 'Vai alla pagina',
                    ),
                  ),
                );
              },
            )
                : Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.list_alt, size: 48, color: Colors.grey[400]),
                  SizedBox(height: 12),
                  Text(
                    'Nessuna sezione trovata',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Premi "Analizza PDF" per estrarre il sommario',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // METODI HELPER
  String _getCsvModeLabel(String mode) {
    switch (mode) {
      case 'catalogo': return 'Catalogo DB';
      case 'autonomo': return 'Autonomo';
      case 'vuoto': return 'Vuoto da digitare';
      default: return 'Autonomo';
    }
  }

  Color _getCsvModeColor(String mode) {
    switch (mode) {
      case 'catalogo': return Colors.blue;
      case 'autonomo': return Colors.green;
      case 'vuoto': return Colors.orange;
      default: return Colors.green;
    }
  }

  Color _getLevelColor(dynamic level) {
    final lvl = int.tryParse(level.toString()) ?? 1;
    switch (lvl) {
      case 1: return Colors.red;
      case 2: return Colors.orange;
      case 3: return Colors.green;
      default: return Colors.blue;
    }
  }

  // METODI PER GESTIONE FILE (ESISTENTI)
  Future<void> _selectPdfFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedPdf = File(result.files.first.path!);
          _status = 'PDF selezionato';
          _extractedData.clear();
          _currentPdfPage = 1;
          _isPdfExpanded = false;
          // Reset campi
          _autoreController.clear();
          _strumentoController.clear();
          _archivioController.clear();
        });
      }
    } catch (e) {
      setState(() => _status = 'Errore: $e');
    }
  }

  void _clearSelection() {
    setState(() {
      _selectedPdf = null;
      _extractedData.clear();
      _csvMode = 'autonomo';
      _status = 'Pronto';
      // Reset campi
      _autoreController.clear();
      _strumentoController.clear();
      _archivioController.clear();
    });
  }

  Future<void> _extractSummary() async {
    if (_selectedPdf == null) return;
    setState(() {
      _isProcessing = true;
      _status = 'Analisi in corso...';
      _extractedData.clear();
    });

    try {
      // Simulazione analisi
      await Future.delayed(Duration(seconds: 2));
      setState(() {
        _status = 'Analisi completata - ${_getCsvModeLabel(_csvMode)}';
        _extractedData = [
          {'titolo': 'Introduzione', 'pagina': '1', 'livello': 1},
          {'titolo': 'Capitolo 1: Fondamenti', 'pagina': '2', 'livello': 1},
          {'titolo': '1.1 Primi concetti', 'pagina': '3', 'livello': 2},
          {'titolo': '1.2 Esempi pratici', 'pagina': '5', 'livello': 2},
          {'titolo': 'Capitolo 2: Applicazioni', 'pagina': '8', 'livello': 1},
          {'titolo': '2.1 Caso studio A', 'pagina': '9', 'livello': 2},
          {'titolo': '2.2 Caso studio B', 'pagina': '12', 'livello': 2},
          {'titolo': 'Conclusione', 'pagina': '15', 'livello': 1},
        ];
      });
    } catch (e) {
      setState(() => _status = 'Errore: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // Mantieni il vecchio metodo per compatibilità
  Future<void> _exportToCsv() async => _exportToCsvWithMetadata();

  // MOBILE
  Widget _buildMobilePdfViewer() {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            color: Colors.grey[800],
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedPdf!.path.split('/').last,
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  'Pag. $_currentPdfPage',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
          Expanded(
            child: SfPdfViewer.file(_selectedPdf!),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileControls() {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.all(12.0),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: _autoreController,
                      decoration: InputDecoration(
                        labelText: 'Autore',
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    SizedBox(height: 12),
                    TextField(
                      controller: _strumentoController,
                      decoration: InputDecoration(
                        labelText: 'Strumento',
                        prefixIcon: Icon(Icons.music_note),
                      ),
                    ),
                    SizedBox(height: 12),
                    TextField(
                      controller: _archivioController,
                      decoration: InputDecoration(
                        labelText: 'Archivio',
                        prefixIcon: Icon(Icons.archive),
                      ),
                    ),
                    SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _extractSummary,
                      icon: Icon(Icons.search),
                      label: Text('ANALIZZA PDF'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange[700],
                        minimumSize: Size(double.infinity, 50),
                      ),
                    ),
                    SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildMobileModeButton('CATALOGO DB', 'catalogo', Colors.blue),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: _buildMobileModeButton('AUTONOMO', 'autonomo', Colors.green),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: _buildMobileModeButton('VUOTO', 'vuoto', Colors.orange),
                        ),
                      ],
                    ),
                    SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _exportToCsvWithMetadata,
                      icon: Icon(Icons.file_download),
                      label: Text('ESPORTA CSV'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green[700],
                        minimumSize: Size(double.infinity, 50),
                      ),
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

  Widget _buildMobileModeButton(String label, String mode, Color color) {
    return GestureDetector(
      onTap: () => setState(() => _csvMode = mode),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: _csvMode == mode ? color.withOpacity(0.15) : Colors.grey[100],
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: _csvMode == mode ? color : Colors.grey[300]!,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: _csvMode == mode ? color : Colors.grey[700],
            fontSize: 10,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}