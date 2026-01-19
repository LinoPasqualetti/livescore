// lib/screens/produci_sommario_pdf_screen.dart - VERSIONE CON TYPEAHEAD
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:sqflite/sqflite.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import '../services/pdf_real_extractor_windows.dart';
import '../services/database_service.dart';
import 'dart:math' as math;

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

  // VARIABILI PER GESTIONE DIMENSIONI PDF VIEWER
  bool _isPdfExpanded = false;

  // VARIABILI PER LISTA BRANI DEL VOLUME
  List<BranoVolume> _braniVolume = List.generate(15, (index) => BranoVolume(numero: index + 1));

  // CAMPI A LIVELLO VOLUME (per riempimento automatico)
  String _autoreVolume = '';
  String _strumentoVolume = '';
  String _archivioVolume = '';

  // LISTE PER TYPEAHEAD DAL DB
  List<String> _autoriList = [];
  List<String> _strumentiList = [];
  List<String> _archiviList = [];

  // CONTROLLERS
  final List<TextEditingController> _paginaControllers = [];
  final List<TextEditingController> _pagDocControllers = [];
  final List<TextEditingController> _titoloControllers = [];
  final List<FocusNode> _paginaFocusNodes = [];
  final List<FocusNode> _pagDocFocusNodes = [];
  final List<FocusNode> _titoloFocusNodes = [];

  // DATABASE SERVICE
  late DatabaseService _databaseService;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _databaseService = DatabaseService();
    _caricaDatiDaDB();
  }

  void _initializeControllers() {
    for (int i = 0; i < _braniVolume.length; i++) {
      _paginaControllers.add(TextEditingController(text: _braniVolume[i].pagina));
      _pagDocControllers.add(TextEditingController(text: _braniVolume[i].pagDoc));
      _titoloControllers.add(TextEditingController(text: _braniVolume[i].titolo));
      _paginaFocusNodes.add(FocusNode());
      _pagDocFocusNodes.add(FocusNode());
      _titoloFocusNodes.add(FocusNode());
    }
  }

  Future<void> _caricaDatiDaDB() async {
    try {
      // 1. Inizializza il servizio se necessario
      if (_databaseService.dbCatalogoAttivo == null) {
        await _databaseService.initialize();
      }

      // 2. USA I METODI ESISTENTI DI DatabaseService
      final autoriDistinct = await _databaseService.getDistinctAutori();
      _autoriList = ['', ...autoriDistinct];

      final strumentiDistinct = await _databaseService.getDistinctStrumenti();
      _strumentiList = ['', ...strumentiDistinct];

      final archiviDistinct = await _databaseService.getDistinctArchivi();
      _archiviList = ['', ...archiviDistinct];

      if (mounted) {
        setState(() {});
      }

      debugPrint('✅ Dati caricati via DatabaseService:');
      debugPrint('   - ${_autoriList.length} autori');
      debugPrint('   - ${_strumentiList.length} strumenti');
      debugPrint('   - ${_archiviList.length} archivi');

    } catch (e) {
      debugPrint('❌ Errore caricamento dati da DatabaseService: $e');

      // Fallback
      _autoriList = [
        '', 'Anonimo', 'Autore Sconosciuto',
        'Bach, Johann Sebastian', 'Beethoven, Ludwig van',
        'Mozart, Wolfgang Amadeus', 'Verdi, Giuseppe',
      ];

      _strumentiList = [
        '', 'Pianoforte', 'Violino', 'Violoncello',
        'Flauto', 'Chitarra', 'Voce', 'Orchestra',
      ];

      _archiviList = [
        '', 'Biblioteca Nazionale Centrale',
        'Archivio di Stato', 'Conservatorio di Musica',
        'Collezione Privata',
      ];

      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _cercaVolumeNelCatalogo() async {
    if (_selectedPdf == null) return;

    try {
      setState(() {
        _isProcessing = true;
        _status = 'Ricerca volume nel catalogo DB...';
      });

      // Estrai nome del volume dal nome del file PDF
      final pdfName = _selectedPdf!.path.split('/').last;
      final volumeName = pdfName.replaceAll('.pdf', '').replaceAll('.PDF', '');

      debugPrint('🔍 Ricerca nel catalogo per: "$volumeName"');

      // Cerca brani simili nel catalogo
      final risultati = await _databaseService.searchFTS(volumeName);

      if (risultati.isNotEmpty) {
        debugPrint('✅ Trovati ${risultati.length} risultati nel catalogo');

        // Estrai autori, strumenti e archivi UNICI dai risultati
        final autoriCatalogo = <String>{};
        final strumentiCatalogo = <String>{};
        final archiviCatalogo = <String>{};

        for (final risultato in risultati) {
          if (risultato['autore'] != null && (risultato['autore'] as String).isNotEmpty) {
            autoriCatalogo.add(risultato['autore'].toString().trim());
          }
          if (risultato['strumento'] != null && (risultato['strumento'] as String).isNotEmpty) {
            strumentiCatalogo.add(risultato['strumento'].toString().trim());
          }
          if (risultato['ArchivioProvenienza'] != null && (risultato['ArchivioProvenienza'] as String).isNotEmpty) {
            archiviCatalogo.add(risultato['ArchivioProvenienza'].toString().trim());
          }
        }

        // Ordina e prepara liste
        final autoriOrdinati = autoriCatalogo.toList()..sort();
        final strumentiOrdinati = strumentiCatalogo.toList()..sort();
        final archiviOrdinati = archiviCatalogo.toList()..sort();

        setState(() {
          // Aggiorna le liste VISIBILI
          _autoriList = ['', ...autoriOrdinati];
          _strumentiList = ['', ...strumentiOrdinati];
          _archiviList = ['', ...archiviOrdinati];

          // Suggerisci il primo valore se i campi sono vuoti
          if (_autoreVolume.isEmpty && autoriOrdinati.isNotEmpty) {
            _autoreVolume = autoriOrdinati.first;
          }
          if (_strumentoVolume.isEmpty && strumentiOrdinati.isNotEmpty) {
            _strumentoVolume = strumentiOrdinati.first;
          }
          if (_archivioVolume.isEmpty && archiviOrdinati.isNotEmpty) {
            _archivioVolume = archiviOrdinati.first;
          }

          _status = '✅ Catalogo DB: trovati ${risultati.length} corrispondenze\n'
              'Autori: ${autoriOrdinati.length}, Strumenti: ${strumentiOrdinati.length}, Archivi: ${archiviOrdinati.length}';
        });

      } else {
        setState(() {
          _status = '⚠️ Nessuna corrispondenza trovata nel catalogo DB per "$volumeName"';
        });
      }

    } catch (e) {
      debugPrint('❌ Errore ricerca catalogo DB: $e');
      setState(() {
        _status = '❌ Errore ricerca nel catalogo DB';
      });
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> _caricaTuttiValoriDB() async {
    try {
      setState(() {
        _status = 'Caricamento tutti i valori dal catalogo...';
      });

      final autoriDistinct = await _databaseService.getDistinctAutori();
      final strumentiDistinct = await _databaseService.getDistinctStrumenti();
      final archiviDistinct = await _databaseService.getDistinctArchivi();

      setState(() {
        _autoriList = ['', ...autoriDistinct];
        _strumentiList = ['', ...strumentiDistinct];
        _archiviList = ['', ...archiviDistinct];

        _status = '✅ Valori completi caricati: '
            '${autoriDistinct.length} autori, '
            '${strumentiDistinct.length} strumenti, '
            '${archiviDistinct.length} archivi';
      });

    } catch (e) {
      debugPrint('❌ Errore caricamento valori completi: $e');
      setState(() {
        _status = '⚠️ Errore caricamento valori, usando cache';
      });
    }
  }

  @override
  void dispose() {
    for (var controller in _paginaControllers) controller.dispose();
    for (var controller in _pagDocControllers) controller.dispose();
    for (var controller in _titoloControllers) controller.dispose();
    for (var focusNode in _paginaFocusNodes) focusNode.dispose();
    for (var focusNode in _pagDocFocusNodes) focusNode.dispose();
    for (var focusNode in _titoloFocusNodes) focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 768;
    final isTablet = MediaQuery.of(context).size.width >= 768 && MediaQuery.of(context).size.width < 1024;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Costruzione Sommario da PDF'),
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
      decoration: const BoxDecoration(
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
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Card(
                    elevation: 8,
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          const Icon(Icons.picture_as_pdf, size: 64, color: Colors.red),
                          const SizedBox(height: 16),
                          const Text(
                            'Nessun PDF selezionato',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Seleziona un file PDF per iniziare l\'analisi',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: _selectPdfFile,
                            icon: const Icon(Icons.attach_file),
                            label: const Text('SELEZIONA PDF'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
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
          _buildPdfViewerSection(isTablet),
          _buildControlsSection(isTablet),
        ],
      );
    }
  }

  Widget _buildPdfViewerSection(bool isTablet) {
    final flexValue = _isPdfExpanded ? (isTablet ? 8 : 9) : (isTablet ? 6 : 5);

    return Expanded(
      flex: flexValue,
      child: Container(
        color: Colors.grey[900],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              color: Colors.grey[800],
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.picture_as_pdf, color: Colors.white, size: 16),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            _selectedPdf!.path.split('/').last,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => _pdfViewerController.previousPage(),
                        icon: const Icon(Icons.chevron_left, color: Colors.white, size: 18),
                        tooltip: 'Pagina precedente',
                        padding: const EdgeInsets.all(2),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[700],
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          'Pag. $_currentPdfPage',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _pdfViewerController.nextPage(),
                        icon: const Icon(Icons.chevron_right, color: Colors.white, size: 18),
                        tooltip: 'Pagina successiva',
                        padding: const EdgeInsets.all(2),
                      ),
                    ],
                  ),
                  if (!isTablet)
                    IconButton(
                      onPressed: () => setState(() => _isPdfExpanded = !_isPdfExpanded),
                      icon: Icon(
                        _isPdfExpanded ? Icons.fullscreen_exit : Icons.fullscreen,
                        color: Colors.white,
                        size: 18,
                      ),
                      tooltip: _isPdfExpanded ? 'Riduci PDF' : 'Espandi PDF',
                      padding: const EdgeInsets.all(2),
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
      ),
    );
  }

  Widget _buildControlsSection(bool isTablet) {
    final flexValue = _isPdfExpanded ? (isTablet ? 4 : 3) : (isTablet ? 6 : 7);

    return Expanded(
      flex: flexValue,
      child: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/SommarioVersoSpartiti.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        child: Container(
          color: Colors.white.withOpacity(0.9),
          child: _buildControlsAndResults(),
        ),
      ),
    );
  }

  Widget _buildMobilePdfViewer() {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            color: Colors.grey[800],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _selectedPdf!.path.split('/').last,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _pdfViewerController.previousPage(),
                      icon: const Icon(Icons.chevron_left, color: Colors.white, size: 18),
                    ),
                    Text('Pag. $_currentPdfPage', style: const TextStyle(color: Colors.white, fontSize: 11)),
                    IconButton(
                      onPressed: () => _pdfViewerController.nextPage(),
                      icon: const Icon(Icons.chevron_right, color: Colors.white, size: 18),
                    ),
                  ],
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
              onPageChanged: (PdfPageChangedDetails details) {
                setState(() => _currentPdfPage = details.newPageNumber);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileControls() {
    return Expanded(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(4.0),
          child: Column(
            children: [
              // RIGA 1: BOTTONI PDF (Cambia, Esporta CSV, Chiudi)
              _buildFileActionsRowMobile(),
              const SizedBox(height: 4),
              // RIGA 2: INFO FILE
              _buildFileInfoCardMobile(),
              const SizedBox(height: 4),
              // RIGA 3: CAMPI VOLUME + ANALISI (MODIFICATO CON TYPEAHEAD)
              _buildCampiVolumeEAnalisiMobile(),
              const SizedBox(height: 4),
              // RIGA 4: TIPO CSV (Modalità)
              _buildCsvTypeCardMobile(),
              const SizedBox(height: 4),
              // RIGA 5: STATO E AZIONI BRANI
              _buildStatusEBraniActionsMobile(),
              const SizedBox(height: 4),
              // RIGA 6: LISTA BRANI ULTRA COMPATTA (MODIFICATO CON TYPEAHEAD)
              _buildBraniListCardMobile(),
              const SizedBox(height: 4),
              // RIGA 7: RISULTATI AUTOMATICI
              if (_extractedData.isNotEmpty) _buildRisultatiCardMobile(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFileActionsRowMobile() {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.all(1),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _selectPdfFile,
                icon: const Icon(Icons.attach_file, size: 10),
                label: const Text('CAMBIA PDF', style: TextStyle(fontSize: 8)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  minimumSize: const Size(0, 24),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _exportToCsv,
                icon: const Icon(Icons.file_download, size: 10),
                label: const Text('ESPORTA CSV', style: TextStyle(fontSize: 8)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  minimumSize: const Size(0, 24),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _clearSelection,
                icon: const Icon(Icons.close, size: 10),
                label: const Text('CHIUDI', style: TextStyle(fontSize: 8)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  minimumSize: const Size(0, 24),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileInfoCardMobile() {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.all(1),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Row(
          children: [
            const Icon(Icons.picture_as_pdf, color: Colors.red, size: 16),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedPdf!.path.split('/').last,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 10),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${(_selectedPdf!.lengthSync() / 1024).toStringAsFixed(1)} KB',
                    style: const TextStyle(fontSize: 8, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCampiVolumeEAnalisiMobile() {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.all(1),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          children: [
            // INFO VOLUME
            const Text('INFO VOLUME:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),

            // RIGA 1: Autore + Strumento (in stessa riga)
            Row(
              children: [
                // Autore (TYPEAHEAD)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('👤', style: TextStyle(fontSize: 9)),
                      SizedBox(
                        height: 24,
                        child: TypeAheadComboBoxMobile(
                          value: _autoreVolume,
                          items: _autoriList,
                          hintText: 'Autore...',
                          onChanged: (value) => setState(() => _autoreVolume = value ?? ''),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                // Strumento (TYPEAHEAD)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🎵', style: TextStyle(fontSize: 9)),
                      SizedBox(
                        height: 24,
                        child: TypeAheadComboBoxMobile(
                          value: _strumentoVolume,
                          items: _strumentiList,
                          hintText: 'Strumento...',
                          onChanged: (value) => setState(() => _strumentoVolume = value ?? ''),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),

            // RIGA 2: Archivio + ANALIZZA PDF
            Row(
              children: [
                // Archivio (TYPEAHEAD)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('📁', style: TextStyle(fontSize: 9)),
                      SizedBox(
                        height: 24,
                        child: TypeAheadComboBoxMobile(
                          value: _archivioVolume,
                          items: _archiviList,
                          hintText: 'Archivio...',
                          onChanged: (value) => setState(() => _archivioVolume = value ?? ''),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                // ANALIZZA PDF
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🔍', style: TextStyle(fontSize: 9)),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isProcessing ? null : _extractSummary,
                          icon: const Icon(Icons.search, size: 10),
                          label: const Text('ANALIZZA', style: TextStyle(fontSize: 8)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange[700],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            minimumSize: const Size(0, 24),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),

            // BOTTONE APPLICA
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _applicaCampiVolumeATutti,
                icon: const Icon(Icons.auto_fix_high, size: 10),
                label: const Text('APPLICA A TUTTI I BRANI', style: TextStyle(fontSize: 8)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  minimumSize: const Size(0, 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCsvTypeCardMobile() {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.all(1),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('MODALITÀ CSV:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            // BOTTONI MODALITÀ CSV
            Row(
              children: [
                _buildCsvModeOptionMobile('catalogo', 'CATALOGO DB', Icons.storage, Colors.blue),
                const SizedBox(width: 2),
                _buildCsvModeOptionMobile('autonomo', 'AUTONOMO', Icons.analytics, Colors.green),
                const SizedBox(width: 2),
                _buildCsvModeOptionMobile('vuoto', 'VUOTO', Icons.edit, Colors.orange),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCsvModeOptionMobile(String mode, String label, IconData icon, Color color) {
    final isSelected = _csvMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: _isProcessing ? null : () async {
          setState(() {
            _csvMode = mode;
            _status = 'Modalità CSV: ${_getCsvModeLabel(mode)}';
          });

          if (mode == 'catalogo' && _selectedPdf != null) {
            setState(() {
              _isProcessing = true;
              _status = 'Ricerca catalogo DB...';
            });

            try {
              await _cercaVolumeNelCatalogo();
            } catch (e) {
              setState(() {
                _status = '❌ Errore ricerca: $e';
              });
            } finally {
              setState(() {
                _isProcessing = false;
              });
            }
          } else if (mode != 'catalogo') {
            await _caricaTuttiValoriDB();
          }
        },
        child: Container(
          height: 32,
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.15) : Colors.grey[100],
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: isSelected ? color : Colors.grey[300]!,
              width: isSelected ? 1 : 0.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: isSelected ? color : Colors.grey[600], size: 12),
              Text(label, style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.bold,
                color: isSelected ? color : Colors.grey[700],
              )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusEBraniActionsMobile() {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.all(1),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          children: [
            Row(
              children: [
                if (_isProcessing)
                  const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5))
                else
                  Icon(Icons.info, color: _status.contains('Errore') ? Colors.red : Colors.blue, size: 12),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _status,
                    style: TextStyle(
                      fontSize: 9,
                      color: _status.contains('Errore') ? Colors.red : Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: _buildMiniButtonMobile(
                    icon: Icons.add,
                    label: 'AGGIUNGI',
                    color: Colors.green,
                    onPressed: _aggiungiRiga,
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: _buildMiniButtonMobile(
                    icon: Icons.upload,
                    label: 'IMPORTA',
                    color: Colors.blue,
                    onPressed: _importaDaCsv,
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: _buildMiniButtonMobile(
                    icon: Icons.download,
                    label: 'ESPORTA',
                    color: Colors.orange,
                    onPressed: _esportaSezioni,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBraniListCardMobile() {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.all(1),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('ELENCO BRANI:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${_braniVolume.length}',
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.blue),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            // INTESTAZIONE COMPATTA CON AUTORE E STRUMENTO
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(2),
              ),
              child: const Row(
                children: [
                  SizedBox(width: 16, child: Text('#', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold))),
                  SizedBox(width: 2),
                  SizedBox(width: 28, child: Text('PAG', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  SizedBox(width: 28, child: Text('DOC', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  Expanded(child: Text('TITOLO', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold))),
                  SizedBox(width: 2),
                  SizedBox(width: 40, child: Text('AUTORE', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  SizedBox(width: 40, child: Text('STRUM', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  SizedBox(width: 28, child: Text('AZIONI', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                ],
              ),
            ),
            const SizedBox(height: 1),
            // LISTA BRANI ULTRA COMPATTA CON AUTORE E STRUMENTO (TYPEAHEAD)
            ..._braniVolume.asMap().entries.map((entry) => _buildBranoItemMobile(entry.key, entry.value)),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Totale: ${_braniVolume.length} brani',
                  style: const TextStyle(fontSize: 8, color: Colors.grey, fontStyle: FontStyle.italic),
                ),
                _buildMiniButtonMobile(
                  icon: Icons.add,
                  label: 'AGGIUNGI',
                  color: Colors.green,
                  onPressed: _aggiungiRiga,
                  extraSmall: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranoItemMobile(int index, BranoVolume brano) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200, width: 0.2)),
        color: index.isEven ? Colors.white : Colors.grey.shade50,
      ),
      padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
      child: Row(
        children: [
          // Numero
          SizedBox(
            width: 16,
            child: Text(
              '${index + 1}.',
              style: const TextStyle(fontSize: 7, color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 2),
          // Pagina
          SizedBox(
            width: 28,
            child: TextField(
              controller: _paginaControllers[index],
              focusNode: _paginaFocusNodes[index],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, height: 1.1),
              decoration: InputDecoration(
                hintText: 'pag',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(1),
                  borderSide: const BorderSide(width: 0.2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 1, vertical: 0),
                isDense: true,
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) => _braniVolume[index].pagina = value,
            ),
          ),
          const SizedBox(width: 2),
          // PagDoc
          SizedBox(
            width: 28,
            child: TextField(
              controller: _pagDocControllers[index],
              focusNode: _pagDocFocusNodes[index],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, height: 1.1),
              decoration: InputDecoration(
                hintText: 'doc',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(1),
                  borderSide: const BorderSide(width: 0.2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 1, vertical: 0),
                isDense: true,
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) => _braniVolume[index].pagDoc = value,
            ),
          ),
          const SizedBox(width: 2),
          // Titolo
          Expanded(
            child: TextField(
              controller: _titoloControllers[index],
              focusNode: _titoloFocusNodes[index],
              style: const TextStyle(fontSize: 9, height: 1.1),
              decoration: InputDecoration(
                hintText: 'Titolo...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(1),
                  borderSide: const BorderSide(width: 0.2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                isDense: true,
              ),
              onChanged: (value) => _braniVolume[index].titolo = value,
            ),
          ),
          const SizedBox(width: 2),
          // Autore (TYPEAHEAD compatto)
          SizedBox(
            width: 40,
            height: 20,
            child: TypeAheadComboBoxMobile(
              value: brano.autore,
              items: _autoriList,
              hintText: '👤',
              onChanged: (value) {
                setState(() {
                  _braniVolume[index].autore = value ?? '';
                });
              },
            ),
          ),
          const SizedBox(width: 2),
          // Strumento (TYPEAHEAD compatto)
          SizedBox(
            width: 40,
            height: 20,
            child: TypeAheadComboBoxMobile(
              value: brano.strumento,
              items: _strumentiList,
              hintText: '🎵',
              onChanged: (value) {
                setState(() {
                  _braniVolume[index].strumento = value ?? '';
                });
              },
            ),
          ),
          const SizedBox(width: 2),
          // 2 BOTTONI AZIONE
          SizedBox(
            width: 28,
            child: Row(
              children: [
                // Apri PDF
                IconButton(
                  icon: const Icon(Icons.open_in_browser, size: 8, color: Colors.blue),
                  onPressed: () {
                    final page = int.tryParse(_braniVolume[index].pagina);
                    if (page != null && page > 0) {
                      _pdfViewerController.jumpToPage(page);
                      setState(() => _showPdfViewer = true);
                    }
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 10, minHeight: 10),
                ),
                // Elimina
                IconButton(
                  icon: const Icon(Icons.delete, size: 8, color: Colors.red),
                  onPressed: () => _rimuoviRiga(index),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 10, minHeight: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniButtonMobile({required IconData icon, required String label, required Color color, required VoidCallback onPressed, bool extraSmall = false}) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: extraSmall ? 8 : 10),
      label: Text(label, style: TextStyle(fontSize: extraSmall ? 7 : 8)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        minimumSize: Size(0, extraSmall ? 16 : 20),
      ),
    );
  }

  Widget _buildRisultatiCardMobile() {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.all(1),
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('BRANI TROVATI:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                  decoration: BoxDecoration(
                    color: _getCsvModeColor(_csvMode).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${_extractedData.length}',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: _getCsvModeColor(_csvMode),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            ..._extractedData.take(3).map((item) => _buildBranoAutomaticoMobile(item)),
            if (_extractedData.length > 3) ...[
              const SizedBox(height: 2),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _importaDatiAutomatici,
                  icon: const Icon(Icons.download, size: 10),
                  label: const Text('IMPORTA TUTTI', style: TextStyle(fontSize: 8)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    minimumSize: const Size(0, 20),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBranoAutomaticoMobile(Map<String, dynamic> item) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200, width: 0.2)),
        color: Colors.grey.shade50,
      ),
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 30,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              item['pagina']?.toString() ?? '0',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.teal),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              item['titolo']?.toString() ?? 'N/D',
              style: const TextStyle(fontSize: 9),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_downward, size: 10, color: Colors.green),
            onPressed: () => _importaSingolaSezione(item),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
          ),
        ],
      ),
    );
  }

  // DESKTOP CONTROLS - RISTRUTTURATO
  Widget _buildControlsAndResults() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          children: [
            // RIGA 1: BOTTONI PDF (Cambia, Esporta CSV, Chiudi)
            _buildFileActionsRowDesktop(),
            const SizedBox(height: 4),
            // RIGA 2: INFO FILE
            _buildFileInfoCardDesktop(),
            const SizedBox(height: 4),
            // RIGA 3: CAMPI VOLUME + ANALISI (MODIFICATO CON TYPEAHEAD)
            _buildCampiVolumeEAnalisiDesktop(),
            const SizedBox(height: 4),
            // RIGA 4: TIPO CSV (Modalità)
            _buildCsvTypeCardDesktop(),
            const SizedBox(height: 4),
            // RIGA 5: STATO E AZIONI BRANI
            _buildStatusEBraniActionsDesktop(),
            const SizedBox(height: 4),
            // RIGA 6: LISTA BRANI (MODIFICATO CON TYPEAHEAD)
            _buildBraniListCardDesktop(),
            const SizedBox(height: 4),
            // RIGA 7: RISULTATI AUTOMATICI
            if (_extractedData.isNotEmpty) _buildRisultatiCardDesktop(),
          ],
        ),
      ),
    );
  }

  Widget _buildFileActionsRowDesktop() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _selectPdfFile,
                icon: const Icon(Icons.attach_file, size: 12),
                label: const Text('CAMBIA PDF', style: TextStyle(fontSize: 9)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _exportToCsv,
                icon: const Icon(Icons.file_download, size: 12),
                label: const Text('ESPORTA CSV', style: TextStyle(fontSize: 9)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _clearSelection,
                icon: const Icon(Icons.close, size: 12),
                label: const Text('CHIUDI', style: TextStyle(fontSize: 9)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileInfoCardDesktop() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.green[50],
            borderRadius: BorderRadius.circular(2),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 12),
              const SizedBox(width: 3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      _selectedPdf!.path.split('/').last,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 9),
                    ),
                    SelectableText(
                      '${(_selectedPdf!.lengthSync() / 1024).toStringAsFixed(1)} KB',
                      style: const TextStyle(fontSize: 8, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCampiVolumeEAnalisiDesktop() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          children: [
            const Text('INFORMAZIONI DEL VOLUME:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),

            // RIGA 1: Autore + Strumento + Archivio + ANALIZZA PDF
            Row(
              children: [
                // Autore (TYPEAHEAD)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('👤 Autore:', style: TextStyle(fontSize: 9, color: Colors.grey)),
                      SizedBox(
                        height: 26,
                        child: TypeAheadComboBoxDesktop(
                          value: _autoreVolume,
                          items: _autoriList,
                          hintText: 'Digita o seleziona...',
                          icon: Icons.person,
                          onChanged: (value) => setState(() => _autoreVolume = value ?? ''),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),

                // Strumento (TYPEAHEAD)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🎵 Strumento:', style: TextStyle(fontSize: 9, color: Colors.grey)),
                      SizedBox(
                        height: 26,
                        child: TypeAheadComboBoxDesktop(
                          value: _strumentoVolume,
                          items: _strumentiList,
                          hintText: 'Digita o seleziona...',
                          icon: Icons.music_note,
                          onChanged: (value) => setState(() => _strumentoVolume = value ?? ''),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),

                // Archivio (TYPEAHEAD)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('📁 Archivio:', style: TextStyle(fontSize: 9, color: Colors.grey)),
                      SizedBox(
                        height: 26,
                        child: TypeAheadComboBoxDesktop(
                          value: _archivioVolume,
                          items: _archiviList,
                          hintText: 'Digita o seleziona...',
                          icon: Icons.folder,
                          onChanged: (value) => setState(() => _archivioVolume = value ?? ''),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),

                // ANALIZZA PDF
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🔍 Analisi:', style: TextStyle(fontSize: 9, color: Colors.grey)),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isProcessing ? null : _extractSummary,
                          icon: const Icon(Icons.search, size: 10),
                          label: const Text('ANALIZZA PDF', style: TextStyle(fontSize: 9)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange[700],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            minimumSize: const Size(0, 26),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 2),

            // RIGA 2: BOTTONE APPLICA + MODALITÀ CSV
            Row(
              children: [
                // BOTTONE APPLICA
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _applicaCampiVolumeATutti,
                    icon: const Icon(Icons.auto_fix_high, size: 10),
                    label: const Text('APPLICA A TUTTI I BRANI', style: TextStyle(fontSize: 8)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purple,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      minimumSize: const Size(0, 22),
                    ),
                  ),
                ),
                const SizedBox(width: 2),

                // MODALITÀ CSV
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300, width: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Row(
                      children: [
                        const Text('Modalità:', style: TextStyle(fontSize: 9, color: Colors.grey)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Row(
                            children: [
                              _buildCsvModeOptionDesktop('catalogo', 'DB', Icons.storage, Colors.blue),
                              const SizedBox(width: 2),
                              _buildCsvModeOptionDesktop('autonomo', 'AUTO', Icons.analytics, Colors.green),
                              const SizedBox(width: 2),
                              _buildCsvModeOptionDesktop('vuoto', 'VUOTO', Icons.edit, Colors.orange),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCsvTypeCardDesktop() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('MODALITÀ CSV:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Row(
              children: [
                _buildCsvModeOptionDesktop('catalogo', 'CATALOGO DB', Icons.storage, Colors.blue),
                const SizedBox(width: 2),
                _buildCsvModeOptionDesktop('autonomo', 'AUTONOMO', Icons.analytics, Colors.green),
                const SizedBox(width: 2),
                _buildCsvModeOptionDesktop('vuoto', 'VUOTO', Icons.edit, Colors.orange),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCsvModeOptionDesktop(String mode, String label, IconData icon, Color color) {
    final isSelected = _csvMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: _isProcessing ? null : () async {
          setState(() {
            _csvMode = mode;
            _status = 'Modalità CSV: ${_getCsvModeLabel(mode)}';
          });

          if (mode == 'catalogo' && _selectedPdf != null) {
            setState(() {
              _isProcessing = true;
              _status = 'Ricerca volume nel catalogo DB...';
            });

            try {
              await _cercaVolumeNelCatalogo();
            } catch (e) {
              setState(() {
                _status = '❌ Errore ricerca catalogo: $e';
              });
            } finally {
              setState(() {
                _isProcessing = false;
              });
            }
          } else if (mode != 'catalogo') {
            await _caricaTuttiValoriDB();
          }
        },
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.15) : Colors.grey[100],
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: isSelected ? color : Colors.grey[300]!,
              width: isSelected ? 1 : 0.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                children: [
                  Icon(icon, color: isSelected ? color : Colors.grey[600], size: 14),
                  if (_isProcessing && mode == 'catalogo' && isSelected)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.orange,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              Text(label, style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.bold,
                color: isSelected ? color : Colors.grey[700],
              )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusEBraniActionsDesktop() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          children: [
            Row(
              children: [
                if (_isProcessing)
                  const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5))
                else
                  Icon(Icons.info, color: _status.contains('Errore') ? Colors.red : Colors.blue, size: 14),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _status,
                    style: TextStyle(
                      fontSize: 9,
                      color: _status.contains('Errore') ? Colors.red : Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: _buildMiniButtonDesktop(
                    icon: Icons.add,
                    label: 'AGGIUNGI BRANO',
                    color: Colors.green,
                    onPressed: _aggiungiRiga,
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: _buildMiniButtonDesktop(
                    icon: Icons.upload,
                    label: 'IMPORTA CSV',
                    color: Colors.blue,
                    onPressed: _importaDaCsv,
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: _buildMiniButtonDesktop(
                    icon: Icons.download,
                    label: 'ESPORTA CSV',
                    color: Colors.orange,
                    onPressed: _esportaSezioni,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBraniListCardDesktop() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('ELENCO BRANI:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${_braniVolume.length}',
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.blue),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            // INTESTAZIONE ULTRA COMPATTA CON AUTORE E STRUMENTO
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: Colors.grey.shade300, width: 0.3),
              ),
              child: const Row(
                children: [
                  SizedBox(width: 25, child: Text('#', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  SizedBox(width: 35, child: Text('PAG.', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  SizedBox(width: 35, child: Text('DOC.', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  Expanded(child: Text('TITOLO DEL BRANO', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold))),
                  SizedBox(width: 2),
                  SizedBox(width: 60, child: Text('AUTORE', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  SizedBox(width: 60, child: Text('STRUMENTO', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  SizedBox(width: 40, child: Text('AZIONI', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center)),
                ],
              ),
            ),
            const SizedBox(height: 1),
            // LISTA BRANI ULTRA COMPATTA CON AUTORE E STRUMENTO (TYPEAHEAD)
            ..._braniVolume.asMap().entries.map((entry) => _buildBranoItemDesktop(entry.key, entry.value)),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Totale: ${_braniVolume.length} brani',
                  style: const TextStyle(fontSize: 8, color: Colors.grey, fontStyle: FontStyle.italic),
                ),
                _buildMiniButtonDesktop(
                  icon: Icons.add,
                  label: 'AGGIUNGI ALTRO BRANO',
                  color: Colors.green,
                  onPressed: _aggiungiRiga,
                  small: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranoItemDesktop(int index, BranoVolume brano) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200, width: 0.2)),
        color: index.isEven ? Colors.white : Colors.grey.shade50,
      ),
      padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
      child: Row(
        children: [
          // Numero
          SizedBox(
            width: 25,
            child: Text(
              '${index + 1}.',
              style: const TextStyle(fontSize: 8, color: Colors.grey, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 2),
          // Pagina
          SizedBox(
            width: 35,
            child: TextField(
              controller: _paginaControllers[index],
              focusNode: _paginaFocusNodes[index],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, height: 2.1),
              decoration: InputDecoration(
                hintText: 'pag',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(1),
                  borderSide: const BorderSide(width: 0.2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 1, vertical: 0),
                isDense: true,
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) => _braniVolume[index].pagina = value,
            ),
          ),
          const SizedBox(width: 2),
          // PagDoc
          SizedBox(
            width: 35,
            child: TextField(
              controller: _pagDocControllers[index],
              focusNode: _pagDocFocusNodes[index],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, height: 2.1),
              decoration: InputDecoration(
                hintText: 'Ndoc',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(1),
                  borderSide: const BorderSide(width: 0.2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 1, vertical: 0),
                isDense: true,
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) => _braniVolume[index].pagDoc = value,
            ),
          ),
          const SizedBox(width: 2),
          // Titolo
          Expanded(
            child: TextField(
              controller: _titoloControllers[index],
              focusNode: _titoloFocusNodes[index],
              style: const TextStyle(fontSize: 10, height: 2.1),
              decoration: InputDecoration(
                hintText: 'Inserisci titolo brano...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(1),
                  borderSide: const BorderSide(width: 0.2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                isDense: true,
              ),
              onChanged: (value) => _braniVolume[index].titolo = value,
            ),
          ),
          const SizedBox(width: 2),
          // Autore (TYPEAHEAD)
          SizedBox(
            width: 60,
            height: 28,
            child: TypeAheadComboBoxMobile(
              value: brano.autore,
              items: _autoriList,
              hintText: 'Autore...',
              onChanged: (value) {
                setState(() {
                  _braniVolume[index].autore = value ?? '';
                });
              },
            ),
          ),
          const SizedBox(width: 2),
          // Strumento (TYPEAHEAD)
          SizedBox(
            width: 60,
            height: 22,
            child: TypeAheadComboBoxMobile(
              value: brano.strumento,
              items: _strumentiList,
              hintText: 'Strumento...',
              onChanged: (value) {
                setState(() {
                  _braniVolume[index].strumento = value ?? '';
                });
              },
            ),
          ),
          const SizedBox(width: 2),
          // 2 BOTTONI AZIONE
          SizedBox(
            width: 40,
            child: Row(
              children: [
                // Apri PDF
                IconButton(
                  icon: const Icon(Icons.open_in_browser, size: 10, color: Colors.blue),
                  onPressed: () {
                    final page = int.tryParse(_braniVolume[index].pagina);
                    if (page != null && page > 0) {
                      _pdfViewerController.jumpToPage(page);
                    }
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  tooltip: 'Apri nel PDF',
                ),
                // Elimina
                IconButton(
                  icon: const Icon(Icons.delete, size: 10, color: Colors.red),
                  onPressed: () => _rimuoviRiga(index),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  tooltip: 'Elimina brano',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniButtonDesktop({required IconData icon, required String label, required Color color, required VoidCallback onPressed, bool small = false}) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: small ? 10 : 12),
      label: Text(label, style: TextStyle(fontSize: small ? 8 : 9)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(vertical: small ? 2 : 3, horizontal: 2),
        minimumSize: Size(0, small ? 20 : 24),
      ),
    );
  }

  Widget _buildRisultatiCardDesktop() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('BRANI TROVATI (ANALISI AUTOMATICA):', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: _getCsvModeColor(_csvMode).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${_extractedData.length}',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: _getCsvModeColor(_csvMode),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 100),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _extractedData.length,
                itemBuilder: (context, index) {
                  final item = _extractedData[index];
                  return _buildBranoAutomaticoDesktop(item, index);
                },
              ),
            ),
            if (_extractedData.isNotEmpty) ...[
              const SizedBox(height: 2),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _importaDatiAutomatici,
                  icon: const Icon(Icons.download, size: 10),
                  label: const Text('IMPORTA TUTTI NELLA LISTA', style: TextStyle(fontSize: 9)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    minimumSize: const Size(0, 24),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBranoAutomaticoDesktop(Map<String, dynamic> item, int index) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200, width: 0.2)),
        color: index.isEven ? Colors.white : Colors.grey.shade50,
      ),
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 35,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              item['pagina']?.toString() ?? '0',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.teal),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              item['titolo']?.toString() ?? 'N/D',
              style: const TextStyle(fontSize: 9),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 40,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.open_in_browser, size: 10, color: Colors.blue),
                  onPressed: () {
                    final page = int.tryParse(item['pagina'].toString());
                    if (page != null) _pdfViewerController.jumpToPage(page);
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_downward, size: 10, color: Colors.green),
                  onPressed: () => _importaSingolaSezione(item),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========== METODI DI GESTIONE ==========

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
          _status = 'PDF selezionato - Pronto per l\'analisi';
          _extractedData.clear();
          _currentPdfPage = 1;
          _isPdfExpanded = false;
          _autoreVolume = '';
          _strumentoVolume = '';
          _archivioVolume = '';

          for (int i = 0; i < _braniVolume.length; i++) {
            _paginaControllers[i].text = '';
            _pagDocControllers[i].text = '';
            _titoloControllers[i].text = '';
            _braniVolume[i] = BranoVolume(numero: i + 1);
          }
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
      _currentPdfPage = 1;
      _isPdfExpanded = false;
      _autoreVolume = '';
      _strumentoVolume = '';
      _archivioVolume = '';
    });
  }

  void _applicaCampiVolumeATutti() {
    setState(() {
      for (var brano in _braniVolume) {
        if (_autoreVolume.isNotEmpty) brano.autore = _autoreVolume;
        if (_strumentoVolume.isNotEmpty) brano.strumento = _strumentoVolume;
        if (_archivioVolume.isNotEmpty) brano.archivio = _archivioVolume;
      }
      _status = 'Campi applicati a tutti i brani';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Campi del volume applicati a tutti i brani'),
        backgroundColor: Colors.purple,
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _aggiungiRiga() {
    setState(() {
      final nuovoBrano = BranoVolume(numero: _braniVolume.length + 1);
      _braniVolume.add(nuovoBrano);

      _paginaControllers.add(TextEditingController(text: nuovoBrano.pagina));
      _pagDocControllers.add(TextEditingController(text: nuovoBrano.pagDoc));
      _titoloControllers.add(TextEditingController(text: nuovoBrano.titolo));
      _paginaFocusNodes.add(FocusNode());
      _pagDocFocusNodes.add(FocusNode());
      _titoloFocusNodes.add(FocusNode());

      _status = 'Aggiunto brano ${_braniVolume.length}';
    });
  }

  void _duplicaBrano(int index) {
    setState(() {
      final branoOriginale = _braniVolume[index];
      final branoDuplicato = BranoVolume(
        numero: _braniVolume.length + 1,
        pagina: branoOriginale.pagina,
        pagDoc: branoOriginale.pagDoc,
        titolo: branoOriginale.titolo,
        autore: branoOriginale.autore,
        strumento: branoOriginale.strumento,
        archivio: branoOriginale.archivio,
      );

      _braniVolume.add(branoDuplicato);
      _paginaControllers.add(TextEditingController(text: branoDuplicato.pagina));
      _pagDocControllers.add(TextEditingController(text: branoDuplicato.pagDoc));
      _titoloControllers.add(TextEditingController(text: branoDuplicato.titolo));
      _paginaFocusNodes.add(FocusNode());
      _pagDocFocusNodes.add(FocusNode());
      _titoloFocusNodes.add(FocusNode());

      _status = 'Brano duplicato - Totale: ${_braniVolume.length}';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Brano duplicato'),
        backgroundColor: Colors.green,
        duration: Duration(milliseconds: 800),
      ),
    );
  }

  void _rimuoviRiga(int index) {
    if (_braniVolume.length > 15) {
      setState(() {
        _paginaControllers[index].dispose();
        _pagDocControllers[index].dispose();
        _titoloControllers[index].dispose();
        _paginaFocusNodes[index].dispose();
        _pagDocFocusNodes[index].dispose();
        _titoloFocusNodes[index].dispose();

        _braniVolume.removeAt(index);
        _paginaControllers.removeAt(index);
        _pagDocControllers.removeAt(index);
        _titoloControllers.removeAt(index);
        _paginaFocusNodes.removeAt(index);
        _pagDocFocusNodes.removeAt(index);
        _titoloFocusNodes.removeAt(index);

        for (int i = 0; i < _braniVolume.length; i++) {
          _braniVolume[i].numero = i + 1;
        }

        _status = 'Brano rimosso - Totale: ${_braniVolume.length}';
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Devi mantenere almeno 15 brani'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _extractSummary() async {
    if (_selectedPdf == null) return;

    setState(() {
      _isProcessing = true;
      _status = 'Analisi approfondita in corso...';
      _extractedData.clear();
    });

    try {
      if (!_selectedPdf!.existsSync()) {
        setState(() => _status = '❌ Il file PDF non è più disponibile');
        Future.delayed(const Duration(seconds: 5), () {
          if (mounted && _status.contains('non è più disponibile')) {
            setState(() => _status = 'Seleziona un nuovo PDF');
          }
        });
        return;
      }

      final extractor = PdfRealExtractorWindows();
      final analysisResult = await extractor.analyzeAndExport(_selectedPdf!);

      if (analysisResult['successo'] == true) {
        final sections = analysisResult['sezioni'] as List<Map<String, dynamic>>;
        setState(() {
          _extractedData = sections;
          _status = '✅ Trovati ${sections.length} brani su ${analysisResult['pagine_coperte']} pagine\nModalità: ${_getCsvModeLabel(_csvMode)}';
        });

        _showDetailedReport(analysisResult);

        final htmlContent = extractor.generateHtmlOutline(sections);
        await _saveHtmlPreview(htmlContent);
      } else {
        setState(() => _status = '⚠️ ${analysisResult['errore']}');
        Future.delayed(const Duration(seconds: 10), () {
          if (mounted && _status.contains('⚠️')) setState(() => _status = 'Riprova l\'analisi');
        });
      }
    } catch (e) {
      setState(() => _status = '❌ Errore: $e');
      Future.delayed(const Duration(seconds: 8), () {
        if (mounted && _status.contains('❌')) setState(() => _status = 'Si è verificato un errore');
      });
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _exportToCsv() async {
    if (_selectedPdf == null) return;
    setState(() => _isProcessing = true);

    try {
      final dir = await getApplicationDocumentsDirectory();
      final String filename;
      final List<List<String>> csvData;

      switch (_csvMode) {
        case 'catalogo': filename = 'catalogo_db_${DateTime.now().millisecondsSinceEpoch}.csv'; csvData = _generateCsvFromCatalog(); break;
        case 'autonomo': filename = 'sommario_${DateTime.now().millisecondsSinceEpoch}.csv'; csvData = _generateCsvAutonomo(); break;
        case 'vuoto': filename = 'template_vuoto_${DateTime.now().millisecondsSinceEpoch}.csv'; csvData = _generateCsvVuoto(); break;
        default: filename = 'sommario_${DateTime.now().millisecondsSinceEpoch}.csv'; csvData = _generateCsvAutonomo();
      }

      final csvPath = p.join(dir.path, filename);
      final csvString = const ListToCsvConverter().convert(csvData);
      _generatedCsv = File(csvPath);
      await _generatedCsv!.writeAsString(csvString, flush: true);

      setState(() => _status = 'CSV esportato in modalità ${_getCsvModeLabel(_csvMode)}');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CSV ${_getCsvModeLabel(_csvMode)} esportato con successo'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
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

  Future<void> _importaDaCsv() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = File(result.files.first.path!);
        final csvString = await file.readAsString();
        final csvData = const CsvToListConverter().convert(csvString);

        // Svuota le prime righe
        for (int i = 0; i < _braniVolume.length && i < 15; i++) {
          setState(() {
            _braniVolume[i].pagina = '';
            _braniVolume[i].pagDoc = '';
            _braniVolume[i].titolo = '';
            _braniVolume[i].autore = '';
            _braniVolume[i].strumento = '';
            _braniVolume[i].archivio = '';
            _paginaControllers[i].text = '';
            _pagDocControllers[i].text = '';
            _titoloControllers[i].text = '';
          });
        }

        int righeImportate = 0;
        for (int i = 1; i < csvData.length && i < 100; i++) { // Salta intestazione
          final row = csvData[i];
          if (row.length >= 3 && righeImportate < 15) {
            setState(() {
              _braniVolume[righeImportate].pagina = row[0].toString();
              _braniVolume[righeImportate].pagDoc = row[1].toString();
              _braniVolume[righeImportate].titolo = row[2].toString();
              _paginaControllers[righeImportate].text = row[0].toString();
              _pagDocControllers[righeImportate].text = row[1].toString();
              _titoloControllers[righeImportate].text = row[2].toString();

              // Importa campi opzionali se presenti
              if (row.length > 3) _braniVolume[righeImportate].autore = row[3].toString();
              if (row.length > 4) _braniVolume[righeImportate].strumento = row[4].toString();
              if (row.length > 5) _braniVolume[righeImportate].archivio = row[5].toString();

              righeImportate++;
            });
          }
        }

        setState(() {
          _status = 'Importati $righeImportate brani dal CSV';
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Importati $righeImportate brani dal CSV'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore durante l\'importazione: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _esportaSezioni() async {
    try {
      // Filtra solo i brani con dati
      final braniConDati = _braniVolume.where((brano) =>
      brano.pagina.isNotEmpty || brano.titolo.isNotEmpty
      ).toList();

      if (braniConDati.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nessun dato da esportare'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      final csvData = <List<String>>[];
      csvData.add(['Pagina', 'PagDoc', 'TitoloBrano', 'Autore', 'Strumento', 'Archivio', 'Volume', 'DataCreazione']);

      for (final brano in braniConDati) {
        csvData.add([
          brano.pagina,
          brano.pagDoc,
          brano.titolo,
          brano.autore,
          brano.strumento,
          brano.archivio,
          _selectedPdf?.path.split('/').last ?? 'Sconosciuto',
          DateTime.now().toIso8601String()
        ]);
      }

      final csvString = const ListToCsvConverter().convert(csvData);
      final dir = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final csvPath = p.join(dir.path, 'brani_volume_$timestamp.csv');
      final csvFile = File(csvPath);
      await csvFile.writeAsString(csvString, flush: true);

      setState(() {
        _status = 'Esportati ${braniConDati.length} brani in CSV';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CSV esportato con ${braniConDati.length} brani'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore durante l\'esportazione: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _importaDatiAutomatici() {
    if (_extractedData.isEmpty) return;

    // Trova le prime righe vuote
    int righeImportate = 0;
    for (final item in _extractedData) {
      final indexVuota = _braniVolume.indexWhere((brano) =>
      brano.pagina.isEmpty && brano.titolo.isEmpty
      );

      if (indexVuota != -1 && righeImportate < 50) { // Massimo 50 importazioni
        setState(() {
          _braniVolume[indexVuota].pagina = item['pagina'].toString();
          _braniVolume[indexVuota].titolo = item['titolo'].toString();
          _paginaControllers[indexVuota].text = item['pagina'].toString();
          _titoloControllers[indexVuota].text = item['titolo'].toString();

          // Applica i campi del volume se impostati
          if (_autoreVolume.isNotEmpty) _braniVolume[indexVuota].autore = _autoreVolume;
          if (_strumentoVolume.isNotEmpty) _braniVolume[indexVuota].strumento = _strumentoVolume;
          if (_archivioVolume.isNotEmpty) _braniVolume[indexVuota].archivio = _archivioVolume;

          righeImportate++;
        });
      } else if (righeImportate < 50) {
        _aggiungiRiga();
        final ultimoIndex = _braniVolume.length - 1;
        setState(() {
          _braniVolume[ultimoIndex].pagina = item['pagina'].toString();
          _braniVolume[ultimoIndex].titolo = item['titolo'].toString();
          _paginaControllers[ultimoIndex].text = item['pagina'].toString();
          _titoloControllers[ultimoIndex].text = item['titolo'].toString();

          // Applica i campi del volume se impostati
          if (_autoreVolume.isNotEmpty) _braniVolume[ultimoIndex].autore = _autoreVolume;
          if (_strumentoVolume.isNotEmpty) _braniVolume[ultimoIndex].strumento = _strumentoVolume;
          if (_archivioVolume.isNotEmpty) _braniVolume[ultimoIndex].archivio = _archivioVolume;

          righeImportate++;
        });
      }
    }

    setState(() {
      _status = 'Importati $righeImportate brani dall\'analisi automatica';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Importati $righeImportate brani nella lista'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _importaSingolaSezione(Map<String, dynamic> sezione) {
    final indexVuota = _braniVolume.indexWhere((brano) =>
    brano.pagina.isEmpty && brano.titolo.isEmpty
    );

    if (indexVuota != -1) {
      setState(() {
        _braniVolume[indexVuota].pagina = sezione['pagina'].toString();
        _braniVolume[indexVuota].titolo = sezione['titolo'].toString();
        _paginaControllers[indexVuota].text = sezione['pagina'].toString();
        _titoloControllers[indexVuota].text = sezione['titolo'].toString();

        // Applica i campi del volume se impostati
        if (_autoreVolume.isNotEmpty) _braniVolume[indexVuota].autore = _autoreVolume;
        if (_strumentoVolume.isNotEmpty) _braniVolume[indexVuota].strumento = _strumentoVolume;
        if (_archivioVolume.isNotEmpty) _braniVolume[indexVuota].archivio = _archivioVolume;
      });
    } else {
      _aggiungiRiga();
      final ultimoIndex = _braniVolume.length - 1;
      setState(() {
        _braniVolume[ultimoIndex].pagina = sezione['pagina'].toString();
        _braniVolume[ultimoIndex].titolo = sezione['titolo'].toString();
        _paginaControllers[ultimoIndex].text = sezione['pagina'].toString();
        _titoloControllers[ultimoIndex].text = sezione['titolo'].toString();

        // Applica i campi del volume se impostati
        if (_autoreVolume.isNotEmpty) _braniVolume[ultimoIndex].autore = _autoreVolume;
        if (_strumentoVolume.isNotEmpty) _braniVolume[ultimoIndex].strumento = _strumentoVolume;
        if (_archivioVolume.isNotEmpty) _braniVolume[ultimoIndex].archivio = _archivioVolume;
      });
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Importato brano: ${sezione['titolo']}'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  // METODI PER CSV GENERATION
  List<List<String>> _generateCsvFromCatalog() {
    final csvData = <List<String>>[
      ['ID_CATALOGO', 'TITOLO', 'DESCRIZIONE', 'PAGINA', 'LIVELLO',
        'CATEGORIA', 'TAGS', 'DATA_INSERIMENTO', 'STATUS', 'NOTE']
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
          DateTime.now().toIso8601String(),
          'ATTIVO',
          'Generato automaticamente dal file: ${_selectedPdf!.path.split('/').last}'
        ]);
      }
    } else {
      csvData.add([
        '1000', 'Esempio voce catalogo', 'Descrizione di esempio', '1', '1',
        'ESEMPIO', 'esempio,template', DateTime.now().toIso8601String(), 'ATTIVO', 'Voce di esempio'
      ]);
    }

    return csvData;
  }

  List<List<String>> _generateCsvAutonomo() {
    final csvData = <List<String>>[
      ['Titolo', 'Pagina', 'Livello', 'Tipo', 'File Fonte', 'Data Estrazione', 'Note']
    ];

    if (_extractedData.isNotEmpty) {
      for (final item in _extractedData) {
        csvData.add([
          item['titolo']?.toString() ?? '',
          item['pagina']?.toString() ?? '',
          item['livello']?.toString() ?? '',
          item['tipo']?.toString() ?? '',
          item['file_fonte']?.toString() ?? _selectedPdf!.path.split('/').last,
          DateTime.now().toIso8601String(),
          'Estratto automaticamente'
        ]);
      }
    } else {
      csvData.add([
        'Nessun dato estratto', '1', '1', 'nessuno',
        _selectedPdf!.path.split('/').last,
        DateTime.now().toIso8601String(),
        'Nessun brano trovato nel PDF'
      ]);
    }

    return csvData;
  }

  List<List<String>> _generateCsvVuoto() {
    return [
      ['SEZIONE', 'TITOLO', 'PAGINA_INIZIO', 'PAGINA_FINE', 'LIVELLO', 'DESCRIZIONE', 'NOTE'],
      ['1', 'Capitolo 1', '1', '10', '1', 'Inserire descrizione', ''],
      ['1.1', 'Sottocapitolo 1.1', '2', '5', '2', 'Inserire descrizione', ''],
      ['1.2', 'Sottocapitolo 1.2', '6', '10', '2', 'Inserire descrizione', ''],
      ['2', 'Capitolo 2', '11', '20', '1', 'Inserire descrizione', ''],
      ['', '', '', '', '', '', ''],
      ['NOTA:', 'Modificare questo template per inserire il sommario manualmente', '', '', '', '', ''],
      ['FILE_ORIGINE:', _selectedPdf?.path.split('/').last ?? 'N/A', '', '', '', '', ''],
      ['DATA_CREAZIONE:', DateTime.now().toIso8601String(), '', '', '', '', ''],
    ];
  }

  // METODI HELPER PER CSV MODE
  String _getCsvModeLabel(String mode) {
    switch (mode) {
      case 'catalogo': return 'Dal catalogo DB';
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

  Future<void> _saveHtmlPreview(String htmlContent) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final htmlPath = p.join(dir.path, 'sommario_${DateTime.now().millisecondsSinceEpoch}.html');
      final htmlFile = File(htmlPath);
      await htmlFile.writeAsString(htmlContent);
      debugPrint('💾 HTML salvato: $htmlPath');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sommario HTML salvato'),
          backgroundColor: Colors.blue,
          duration: Duration(seconds: 1),
        ),
      );
    } catch (e) {
      debugPrint('❌ Errore salvataggio HTML: $e');
    }
  }

  void _showDetailedReport(Map<String, dynamic> analysisResult) {
    final sections = analysisResult['sezioni'] as List<Map<String, dynamic>>;
    final metadata = analysisResult['metadata'] as Map<String, dynamic>;

    String report = '📊 REPORT ANALISI PDF\n\n';
    report += '📄 File: ${metadata['nome']}\n';
    report += '📏 Dimensioni: ${metadata['dimensione_kb']} KB\n';
    report += '📈 Brani trovati: ${sections.length}\n';
    report += '📖 Pagine coperte: ${analysisResult['pagine_coperte']}\n';
    report += '📋 Modalità CSV: ${_getCsvModeLabel(_csvMode)}\n';
    report += '⏱️ Tempo elaborazione: ${analysisResult['tempo_elaborazione']}\n\n';
    report += '📋 BRANI ESTRATTI:\n';

    for (int i = 0; i < sections.length && i < 10; i++) {
      final section = sections[i];
      report += '  • ${section['titolo']} (Pag. ${section['pagina']})\n';
    }

    if (sections.length > 10) report += '  ... e altri ${sections.length - 10} brani\n';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📊 Report Analisi'),
        content: SingleChildScrollView(
          child: Text(report, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CHIUDI', style: TextStyle(fontSize: 11)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _importaDatiAutomatici();
            },
            child: const Text('IMPORTA NELLA LISTA', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

// ========== WIDGET TYPEAHEAD (ORA FUORI dalla classe principale) ==========

// TYPEAHEAD PER DESKTOP
class TypeAheadComboBoxDesktop extends StatelessWidget {
  final String value;
  final List<String> items;
  final String hintText;
  final double width;
  final IconData? icon;
  final Function(String?) onChanged;

  const TypeAheadComboBoxDesktop({
    required this.value,
    required this.items,
    required this.hintText,
    this.width = 150,
    this.icon,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final controller = TextEditingController(text: value);

    return SizedBox(
      width: width,
      child: TypeAheadField(
        textFieldConfiguration: TextFieldConfiguration(
          controller: controller,
          style: const TextStyle(fontSize: 11),
          decoration: InputDecoration(
            hintText: hintText,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(2),
              borderSide: BorderSide(color: Colors.grey.shade400),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            prefixIcon: icon != null ? Icon(icon, size: 14) : null,
            isDense: true,
          ),
          onChanged: (value) {
            if (value.isEmpty) {
              onChanged(null);
            }
          },
        ),
        suggestionsCallback: (pattern) async {
          if (pattern.isEmpty) return items;
          return items.where((item) {
            return item.toLowerCase().contains(pattern.toLowerCase());
          }).toList();
        },
        itemBuilder: (context, suggestion) {
          return ListTile(
            dense: true,
            title: Text(
              suggestion.isEmpty ? '(Vuoto)' : suggestion,
              style: TextStyle(
                fontSize: 11,
                fontStyle: suggestion.isEmpty ? FontStyle.italic : FontStyle.normal,
                color: suggestion.isEmpty ? Colors.grey : Colors.black,
              ),
            ),
          );
        },
        onSuggestionSelected: (suggestion) {
          controller.text = suggestion;
          onChanged(suggestion);
        },
        noItemsFoundBuilder: (context) => const Padding(
          padding: EdgeInsets.all(8.0),
          child: Text('Nessun risultato', style: TextStyle(fontSize: 11)),
        ),
        hideOnEmpty: false,
        hideOnLoading: false,
        hideOnError: false,
        keepSuggestionsOnLoading: true,
        minCharsForSuggestions: 0,
      ),
    );
  }
}

// TYPEAHEAD PER MOBILE/COMPATTO
class TypeAheadComboBoxMobile extends StatelessWidget {
  final String value;
  final List<String> items;
  final String hintText;
  final double width;
  final Function(String?) onChanged;

  const TypeAheadComboBoxMobile({
    required this.value,
    required this.items,
    required this.hintText,
    this.width = 80,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final controller = TextEditingController(text: value);

    return SizedBox(
      width: width,
      child: TypeAheadField(
        textFieldConfiguration: TextFieldConfiguration(
          controller: controller,
          style: const TextStyle(fontSize: 10),
          decoration: InputDecoration(
            hintText: hintText,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(1),
              borderSide: const BorderSide(width: 0.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            isDense: true,
          ),
          onChanged: (value) {
            if (value.isEmpty) {
              onChanged(null);
            }
          },
        ),
        suggestionsCallback: (pattern) async {
          if (pattern.isEmpty) return items;
          return items.where((item) {
            return item.toLowerCase().contains(pattern.toLowerCase());
          }).toList();
        },
        itemBuilder: (context, suggestion) {
          return ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
            title: Text(
              suggestion.isEmpty ? '(Vuoto)' : suggestion,
              style: TextStyle(
                fontSize: 9,
                fontStyle: suggestion.isEmpty ? FontStyle.italic : FontStyle.normal,
                color: suggestion.isEmpty ? Colors.grey : Colors.black,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        },
        onSuggestionSelected: (suggestion) {
          controller.text = suggestion;
          onChanged(suggestion);
        },
        suggestionsBoxDecoration: SuggestionsBoxDecoration(
          constraints: BoxConstraints(maxHeight: 120),
        ),
        hideSuggestionsOnKeyboardHide: true,
        minCharsForSuggestions: 0,
      ),
    );
  }
}

// ========== CLASSE BRANOVOLUME (DEVE STARE ALLA FINE) ==========

class BranoVolume {
  int numero;
  String pagina;
  String pagDoc;
  String titolo;
  String autore;
  String strumento;
  String archivio;

  BranoVolume({
    required this.numero,
    this.pagina = '',
    this.pagDoc = '',
    this.titolo = '',
    this.autore = '',
    this.strumento = '',
    this.archivio = '',
  });
}