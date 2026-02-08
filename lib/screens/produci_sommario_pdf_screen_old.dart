// lib/screens/produci_sommario_pdf_screen.dart - VERSIONE CORRETTA
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import '../services/database_service.dart';
import './widgets/pdf_viewer_sf_widget.dart';
import '../services/pdf_analyzer_service.dart';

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
  String _csvMode = 'vuoto';

  int _currentPdfPage = 1;
  bool _showPdfViewer = true;
  bool _isPdfExpanded = false;
  int _pdfRebuildKey = 0;

  List<BranoVolume> _braniVolume = [];

  String _archivioVolume = '';

  List<String> _autoriList = [];
  List<String> _strumentiList = [];
  List<String> _archiviList = [];

  final List<TextEditingController> _paginaControllers = [];
  final List<TextEditingController> _pagDocControllers = [];
  final List<TextEditingController> _titoloControllers = [];
  final List<FocusNode> _paginaFocusNodes = [];
  final List<FocusNode> _pagDocFocusNodes = [];
  final List<FocusNode> _titoloFocusNodes = [];

  late DatabaseService _databaseService;
  late PdfAnalyzerService _pdfAnalyzerService;

  @override
  void initState() {
    super.initState();
    _databaseService = DatabaseService();
    _pdfAnalyzerService = PdfAnalyzerService();
    _pdfAnalyzerService.initialize();
    _caricaDatiDaDB();

    // Inizializza solo il primo elemento come Volume
    /*if (_braniVolume.isEmpty) {
      _braniVolume.add(BranoVolume(
        numero: 1,
        tipoDocu: 'V',
        numPag: '0',
        titolo: 'Nessun PDF selezionato',
      ));

      // Aggiungi 14 elementi vuoti
      for (int i = 0; i < 14; i++) {
        _braniVolume.add(BranoVolume(
          numero: i + 2,
          tipoDocu: 'B',
          numPag: '',
          titolo: '',
        ));
      }
    }*/
  }

  void _initializeControllers() {
    // Pulisci eventuali controller esistenti
    for (var controller in _paginaControllers) controller.dispose();
    for (var controller in _pagDocControllers) controller.dispose();
    for (var controller in _titoloControllers) controller.dispose();
    for (var focusNode in _paginaFocusNodes) focusNode.dispose();
    for (var focusNode in _pagDocFocusNodes) focusNode.dispose();
    for (var focusNode in _titoloFocusNodes) focusNode.dispose();

    _paginaControllers.clear();
    _pagDocControllers.clear();
    _titoloControllers.clear();
    _paginaFocusNodes.clear();
    _pagDocFocusNodes.clear();
    _titoloFocusNodes.clear();

    // Se non ci sono brani, inizializza con valori di default
    if (_braniVolume.isEmpty) {
      _braniVolume.add(BranoVolume(
        numero: 1,
        tipoDocu: 'V',
        numPag: '0',
        titolo: 'Nessun PDF selezionato',
      ));

      for (int i = 0; i < 14; i++) {
        _braniVolume.add(BranoVolume(
          numero: i + 2,
          tipoDocu: 'B',
          numPag: '',
          titolo: '',
        ));
      }
    }

    // Inizializza i controller
    for (int i = 0; i < _braniVolume.length; i++) {
      _paginaControllers.add(TextEditingController(text: _braniVolume[i].numPag));
      _pagDocControllers.add(TextEditingController(text: _braniVolume[i].numOrig));
      _titoloControllers.add(TextEditingController(text: _braniVolume[i].titolo));
      _paginaFocusNodes.add(FocusNode());
      _pagDocFocusNodes.add(FocusNode());
      _titoloFocusNodes.add(FocusNode());
    }
  }

  // Nell'initState, dove inizializzi il service:
  Future<void> _initializePdfAnalyzer() async {
    try {
      print('🔄 Inizializzazione PdfAnalyzerService...');  // invece di debugPrint
      await _pdfAnalyzerService.initialize();
      print('✅ PdfAnalyzerService inizializzato con successo');  // invece di debugPrint
    } catch (e) {
      print('❌ Errore inizializzazione PdfAnalyzerService: $e');  // invece di debugPrint
      setState(() {
        _status = '⚠️ Servizio analisi PDF non disponibile';
      });
    }
  }
  Future<void> _caricaDatiDaDB() async {
    try {
      if (_databaseService.dbCatalogoAttivo == null) {
        await _databaseService.initialize();
      }

      final autoriDistinct = await _databaseService.getDistinctAutori();
      _autoriList = ['', ...autoriDistinct];

      final strumentiDistinct = await _databaseService.getDistinctStrumenti();
      _strumentiList = ['', ...strumentiDistinct];

      final archiviDistinct = await _databaseService.getDistinctArchivi();
      _archiviList = ['', ...archiviDistinct];

      if (mounted) {
        setState(() {});
      }

      debugPrint('✓ Dati caricati via DatabaseService:');
      debugPrint('   - ${_autoriList.length} autori');
      debugPrint('   - ${_strumentiList.length} strumenti');
      debugPrint('   - ${_archiviList.length} archivi');

    } catch (e) {
      debugPrint('❌ Errore caricamento dati da DatabaseService: $e');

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

      final pdfName = _selectedPdf!.path.split('/').last;
      final volumeName = pdfName.replaceAll('.pdf', '').replaceAll('.PDF', '');

      debugPrint('🔍 Ricerca nel catalogo per: "$volumeName"');

      final risultati = await _databaseService.searchFTS(volumeName);

      if (risultati.isNotEmpty) {
        debugPrint('✓ Trovati ${risultati.length} risultati nel catalogo');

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

        final autoriOrdinati = autoriCatalogo.toList()..sort();
        final strumentiOrdinati = strumentiCatalogo.toList()..sort();
        final archiviOrdinati = archiviCatalogo.toList()..sort();

        setState(() {
          _autoriList = ['', ...autoriOrdinati];
          _strumentiList = ['', ...strumentiOrdinati];
          _archiviList = ['', ...archiviOrdinati];

          if (_archivioVolume.isEmpty && archiviOrdinati.isNotEmpty) {
            _archivioVolume = archiviOrdinati.first;
          }

          _status = '✓ Catalogo DB: trovati ${risultati.length} corrispondenze\n'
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

        _status = '✓ Valori completi caricati: '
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
        actions: [
          IconButton(
            icon: const Icon(Icons.attach_file),
            onPressed: _selectPdfFile,
            tooltip: 'Seleziona PDF',
          ),

          if (_selectedPdf != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _selectPdfFile,
              tooltip: 'Cambia PDF',
            ),

          if (_selectedPdf != null)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _clearSelection,
              tooltip: 'Chiudi PDF',
            ),

          if (_selectedPdf != null && !isMobile)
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
        ],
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
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _importaDaCsv,
                            icon: const Icon(Icons.upload_file),
                            label: const Text('IMPORTA CSV ESISTENTE'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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
      child: _selectedPdf != null
          ? PdfViewerSfWidget(
        key: ValueKey('pdf_viewer_$_pdfRebuildKey'),
        pdfPath: _selectedPdf!.path,
        title: _selectedPdf!.path.split('/').last,
        initialPage: _currentPdfPage,
        backgroundColor: Colors.grey[900],
      )
          : Container(
        color: Colors.grey[900],
        child: const Center(
          child: Text(
            'Nessun PDF selezionato',
            style: TextStyle(color: Colors.white),
          ),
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
          child: Column(
            children: [
              _buildPdfManagementCard(false),
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Column(
                      children: [
                        _buildCampiVolumeEAnalisi(),
                        const SizedBox(height: 4),
                        _buildCsvTypeCard(),
                        const SizedBox(height: 4),
                        _buildStatusEBraniActions(),
                        const SizedBox(height: 4),
                        _buildEditingStyleList(),
                        const SizedBox(height: 4),
                        if (_extractedData.isNotEmpty) _buildRisultatiCard(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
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
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  'Pag. $_currentPdfPage',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ],
            ),
          ),

          Expanded(
            child: _selectedPdf != null
                ? PdfViewerSfWidget(
              key: ValueKey('pdf_viewer_mobile_$_pdfRebuildKey'),
              pdfPath: _selectedPdf!.path,
              title: _selectedPdf!.path.split('/').last,
              initialPage: _currentPdfPage,
              backgroundColor: Colors.grey[900],
            )
                : const Center(
              child: Text('Nessun PDF selezionato'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileControls() {
    final isMobile = true; // Forziamo mobile in questo contesto

    return Expanded(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(4.0),
          child: Column(
            children: [
              _buildPdfManagementCard(isMobile),
              const SizedBox(height: 4),
              _buildCampiVolumeEAnalisi(),
              const SizedBox(height: 4),
              _buildCsvTypeCard(),
              const SizedBox(height: 4),
              _buildStatusEBraniActions(),
              const SizedBox(height: 4),
              _buildEditingStyleList(),
              const SizedBox(height: 4),
              if (_extractedData.isNotEmpty) _buildRisultatiCard(),
            ],
          ),
        ),
      ),
    );
  }

  // WIDGET RESPONSIVI UNIFICATI

  Widget _buildPdfManagementCard([bool? forceMobile]) {
    final isMobile = forceMobile ?? MediaQuery.of(context).size.width < 768;

    if (_selectedPdf == null) {
      return Container();
    }

    return Card(
      elevation: isMobile ? 1 : 2,
      margin: isMobile ? const EdgeInsets.all(1) : const EdgeInsets.all(8),
      child: Padding(
        padding: isMobile ? const EdgeInsets.all(4.0) : const EdgeInsets.all(8.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isMobile ? 'FILE PDF:' : 'File PDF:',
                    style: TextStyle(
                      fontSize: isMobile ? 8 : 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _selectedPdf!.path.split('/').last,
                    style: TextStyle(
                      fontSize: isMobile ? 9 : 12,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            isMobile
                ? Row(
              children: [
                _buildResponsiveButton(
                  icon: Icons.attach_file,
                  label: 'MODIFICA',
                  color: Colors.blue,
                  onPressed: _selectPdfFile,
                  isMobile: true,
                ),
                const SizedBox(width: 2),
                _buildResponsiveButton(
                  icon: Icons.close,
                  label: 'CHIUDI',
                  color: Colors.red,
                  onPressed: _clearSelection,
                  isMobile: true,
                ),
              ],
            )
                : Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.attach_file, size: 16),
                  onPressed: _selectPdfFile,
                  tooltip: 'Seleziona/Modifica PDF',
                  color: Colors.blue,
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: _clearSelection,
                  tooltip: 'Chiudi PDF',
                  color: Colors.red,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCampiVolumeEAnalisi() {
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Card(
      elevation: isMobile ? 1 : 1,
      margin: isMobile ? const EdgeInsets.all(1) : const EdgeInsets.all(4),
      child: Padding(
        padding: isMobile ? const EdgeInsets.all(4.0) : const EdgeInsets.all(4.0),
        child: Column(
          children: [
            Text(
              isMobile ? 'ARCHIVIO VOLUME:' : 'ARCHIVIO DEL VOLUME:',
              style: TextStyle(
                fontSize: isMobile ? 10 : 10,
                fontWeight: FontWeight.bold,
                color: Colors.teal[800],
              ),
            ),
            const SizedBox(height: 2),

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMobile ? '📁' : '📁 Archivio:',
                        style: TextStyle(
                          fontSize: isMobile ? 9 : 9,
                          color: Colors.grey,
                        ),
                      ),
                      SizedBox(
                        height: isMobile ? 24 : 26,
                        child: _buildDropdownResponsive(
                          value: _archivioVolume,
                          items: _archiviList,
                          hintText: isMobile ? 'Archivio...' : 'Digita o seleziona archivio...',
                          icon: Icons.folder,
                          isMobile: isMobile,
                          onChanged: (value) {
                            setState(() => _archivioVolume = value ?? '');
                            if (_braniVolume.isNotEmpty) {
                              _braniVolume[0].archivio = value ?? '';
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            SizedBox(height: isMobile ? 2 : 4),

            SizedBox(
              width: double.infinity,
              child: _buildResponsiveButton(
                icon: Icons.auto_fix_high,
                label: isMobile ? 'APPLICA A TUTTI I BRANI' : 'APPLICA ARCHIVIO A TUTTI I BRANI',
                color: Colors.purple,
                onPressed: _applicaCampiVolumeATutti,
                isMobile: isMobile,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCsvTypeCard() {
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Card(
      elevation: isMobile ? 1 : 1,
      margin: isMobile ? const EdgeInsets.all(1) : const EdgeInsets.all(4),
      child: Padding(
        padding: isMobile ? const EdgeInsets.all(4.0) : const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MODALITÀ CSV:',
              style: TextStyle(
                fontSize: isMobile ? 10 : 10,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                _buildCsvModeOption('catalogo', 'CATALOGO DB', Icons.storage, Colors.blue, isMobile),
                SizedBox(width: isMobile ? 2 : 2),
                _buildCsvModeOption('autonomo', 'AUTONOMO', Icons.analytics, Colors.green, isMobile),
                SizedBox(width: isMobile ? 2 : 2),
                _buildCsvModeOption('vuoto', 'VUOTO', Icons.edit, Colors.orange, isMobile),
                SizedBox(width: isMobile ? 2 : 2),
                _buildCsvModeOption('analizza', isMobile ? 'ANALIZZA' : 'ANALIZZA', Icons.search, Colors.red, isMobile),
              ],
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildCsvModeOption(String mode, String label, IconData icon, Color color, bool isMobile) {
    final isSelected = _csvMode == mode;
    final containerHeight = isMobile ? 32.0 : 40.0;
    final iconSize = isMobile ? 12.0 : 14.0;
    final fontSize = isMobile ? 8.0 : 8.0;

    return Expanded(
      child: GestureDetector(
        onTap: _isProcessing ? null : () async {
          print('🎯 CLICK su modalità CSV: $mode ($label)');  // DEBUG AGGIUNTO

          setState(() {
            _csvMode = mode;
            _status = 'Modalità CSV: ${_getCsvModeLabel(mode)}';
          });

          if (mode == 'catalogo' && _selectedPdf != null) {
            print('🔍 Avvio ricerca catalogo DB...');  // DEBUG AGGIUNTO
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
          } else if (mode == 'analizza' && _selectedPdf != null) {
            print('🔍 CLICK SU ANALIZZA PDF - Chiamo _extractSummary()');  // DEBUG AGGIUNTO
            await _extractSummary();  // QUESTA È LA FUNZIONE CHE MANCA!
          } else if (mode != 'catalogo' && mode != 'analizza') {
            print('📥 Caricamento valori DB completi...');  // DEBUG AGGIUNTO
            await _caricaTuttiValoriDB();
          }
        },
        child: Container(
          height: containerHeight,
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
                  Icon(icon, color: isSelected ? color : Colors.grey[600], size: iconSize),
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
              Text(
                label,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? color : Colors.grey[700],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildStatusEBraniActions() {
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Card(
      elevation: isMobile ? 1 : 1,
      margin: isMobile ? const EdgeInsets.all(1) : const EdgeInsets.all(4),
      child: Padding(
        padding: isMobile ? const EdgeInsets.all(4.0) : const EdgeInsets.all(4.0),
        child: Column(
          children: [
            Row(
              children: [
                if (_isProcessing)
                  SizedBox(
                    width: isMobile ? 12 : 14,
                    height: isMobile ? 12 : 14,
                    child: const CircularProgressIndicator(strokeWidth: 1.5),
                  )
                else
                  Icon(
                    Icons.info,
                    color: _status.contains('Errore') ? Colors.red : Colors.blue,
                    size: isMobile ? 12 : 14,
                  ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _status,
                    style: TextStyle(
                      fontSize: isMobile ? 9 : 9,
                      color: _status.contains('Errore') ? Colors.red : Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: isMobile ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: _buildResponsiveButton(
                    icon: Icons.add,
                    label: isMobile ? 'AGGIUNGI' : 'AGGIUNGI BRANO',
                    color: Colors.green,
                    onPressed: _aggiungiRiga,
                    isMobile: isMobile,
                  ),
                ),
                SizedBox(width: isMobile ? 2 : 2),
                Expanded(
                  child: _buildResponsiveButton(
                    icon: Icons.upload,
                    label: isMobile ? 'IMPORTA' : 'IMPORTA CSV',
                    color: Colors.blue,
                    onPressed: _importaDaCsv,
                    isMobile: isMobile,
                  ),
                ),
                SizedBox(width: isMobile ? 2 : 2),
                Expanded(
                  child: _buildResponsiveButton(
                    icon: Icons.download,
                    label: isMobile ? 'ESPORTA' : 'ESPORTA CSV',
                    color: Colors.orange,
                    onPressed: _esportaSezioni,
                    isMobile: isMobile,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRisultatiCard() {
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Card(
      elevation: isMobile ? 1 : 1,
      margin: isMobile ? const EdgeInsets.all(1) : const EdgeInsets.all(4),
      child: Padding(
        padding: isMobile ? const EdgeInsets.all(4.0) : const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isMobile ? 'BRANI TROVATI:' : 'BRANI TROVATI (ANALISI AUTOMATICA):',
                  style: TextStyle(
                    fontSize: isMobile ? 10 : 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: _getCsvModeColor(_csvMode).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${_extractedData.length}',
                    style: TextStyle(
                      fontSize: isMobile ? 9 : 9,
                      fontWeight: FontWeight.bold,
                      color: _getCsvModeColor(_csvMode),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            if (isMobile)
              ..._extractedData.take(3).map((item) => _buildBranoAutomatico(item, true)),
            if (!isMobile)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 100),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _extractedData.length,
                  itemBuilder: (context, index) {
                    final item = _extractedData[index];
                    return _buildBranoAutomatico(item, false, index);
                  },
                ),
              ),
            if (_extractedData.isNotEmpty) ...[
              const SizedBox(height: 2),
              SizedBox(
                width: double.infinity,
                child: _buildResponsiveButton(
                  icon: Icons.download,
                  label: isMobile ? 'IMPORTA TUTTI' : 'IMPORTA TUTTI NELLA LISTA',
                  color: Colors.purple,
                  onPressed: _importaDatiAutomatici,
                  isMobile: isMobile,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBranoAutomatico(Map<String, dynamic> item, bool isMobile, [int? index]) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade200, width: 0.2)),
        color: (index != null && index.isEven) ? Colors.white : Colors.grey.shade50,
      ),
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: isMobile ? 30 : 35,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              item['pagina']?.toString() ?? '0',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: Colors.teal,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              item['titolo']?.toString() ?? 'N/D',
              style: const TextStyle(fontSize: 9),
              overflow: TextOverflow.ellipsis,
              maxLines: isMobile ? 1 : null,
            ),
          ),
          if (!isMobile)
            SizedBox(
              width: 40,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.open_in_browser, size: 10, color: Colors.blue),
                    onPressed: () {
                      final page = int.tryParse(item['pagina'].toString());
                      if (page != null) {
                        setState(() {
                          _currentPdfPage = page;
                          _pdfRebuildKey++;
                        });
                      }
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
          if (isMobile)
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

  // WIDGET HELPER UNIFICATI

  Widget _buildResponsiveButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
    required bool isMobile,
  }) {
    final iconSize = isMobile ? 10.0 : 12.0;
    final fontSize = isMobile ? 8.0 : 9.0;
    final padding = isMobile
        ? const EdgeInsets.symmetric(vertical: 2, horizontal: 2)
        : const EdgeInsets.symmetric(vertical: 3, horizontal: 4);
    final minHeight = isMobile ? 20.0 : 24.0;

    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: iconSize),
      label: Text(label, style: TextStyle(fontSize: fontSize)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: padding,
        minimumSize: Size(0, minHeight),
      ),
    );
  }

  Widget _buildDropdownResponsive({
    required String value,
    required List<String> items,
    required String hintText,
    IconData? icon,
    required bool isMobile,
    required Function(String?) onChanged,
  }) {
    final cleanItems = items.where((item) => item.isNotEmpty).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        return Autocomplete<String>(
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) return cleanItems;
            return cleanItems.where((String option) =>
                option.toLowerCase().contains(textEditingValue.text.toLowerCase()));
          },
          onSelected: onChanged,
          fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
            if (value.isNotEmpty && textEditingController.text.isEmpty) {
              textEditingController.text = value;
            }

            return TextField(
              controller: textEditingController,
              focusNode: focusNode,
              onChanged: (val) => onChanged(val),
              style: TextStyle(
                fontSize: isMobile ? 9 : 12,
                color: Colors.black,
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: const TextStyle(color: Colors.black54),
                prefixIcon: icon != null && !isMobile
                    ? Icon(icon, size: 16, color: Colors.black54)
                    : null,
                fillColor: Colors.white,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(isMobile ? 1 : 4),
                  borderSide: const BorderSide(width: 0.2, color: Colors.black26),
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 4 : 8,
                  vertical: isMobile ? 0 : 4,
                ),
                isDense: true,
                suffixIcon: const Icon(Icons.arrow_drop_down, color: Colors.black54),
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return ExcludeSemantics(
              child: Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: isMobile ? 2.0 : 4.0,
                  color: Colors.white,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: isMobile ? 200 : 300),
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: options.length,
                        itemBuilder: (context, index) {
                          final option = options.elementAt(index);
                          return ListTile(
                            title: Text(
                                option,
                                style: TextStyle(
                                    color: Colors.black,
                                    fontSize: isMobile ? 10 : 12
                                )
                            ),
                            onTap: () => onSelected(option),
                            dense: true,
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // FUNZIONI DI BUSINESS LOGIC (rimangono invariate)

  void _openInPdf(int index) {
    final pageText = _braniVolume[index].numPag.trim();
    final page = int.tryParse(pageText);

    if (page != null && page > 0) {
      setState(() {
        _currentPdfPage = page;
        _showPdfViewer = true;
        _pdfRebuildKey++;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Navigazione alla pagina $page...'),
          duration: const Duration(seconds: 1),
          backgroundColor: Colors.blue,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pagina non valida. Inserire un numero di pagina.'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _selectPdfFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final fileName = result.files.first.name.replaceAll('.pdf', '').replaceAll('.PDF', '');

        // Pulisci le liste esistenti
        for (var controller in _paginaControllers) controller.dispose();
        for (var controller in _pagDocControllers) controller.dispose();
        for (var controller in _titoloControllers) controller.dispose();
        for (var focusNode in _paginaFocusNodes) focusNode.dispose();
        for (var focusNode in _pagDocFocusNodes) focusNode.dispose();
        for (var focusNode in _titoloFocusNodes) focusNode.dispose();

        _paginaControllers.clear();
        _pagDocControllers.clear();
        _titoloControllers.clear();
        _paginaFocusNodes.clear();
        _pagDocFocusNodes.clear();
        _titoloFocusNodes.clear();
        _braniVolume.clear();

        // Inizializza il Volume (primo elemento)
        _braniVolume.add(BranoVolume(
          numero: 1,
          tipoDocu: 'V',
          numPag: '0',
          titolo: fileName,
        ));

        // Aggiungi 14 elementi vuoti
        for (int i = 0; i < 14; i++) {
          _braniVolume.add(BranoVolume(
            numero: i + 2,
            tipoDocu: 'B',
            numPag: '',
            titolo: '',
          ));
        }

        // Inizializza i controller per tutti gli elementi
        for (int i = 0; i < _braniVolume.length; i++) {
          _paginaControllers.add(TextEditingController(text: _braniVolume[i].numPag));
          _pagDocControllers.add(TextEditingController(text: _braniVolume[i].numOrig));
          _titoloControllers.add(TextEditingController(text: _braniVolume[i].titolo));
          _paginaFocusNodes.add(FocusNode());
          _pagDocFocusNodes.add(FocusNode());
          _titoloFocusNodes.add(FocusNode());
        }

        setState(() {
          _selectedPdf = File(result.files.first.path!);
          _status = 'PDF selezionato - Pronto per l\'analisi';
          _extractedData.clear();
          _currentPdfPage = 1;
          _isPdfExpanded = false;
          _pdfRebuildKey++;
          _csvMode = 'vuoto';
        });
      }
    } catch (e) {
      setState(() => _status = 'Errore: $e');
    }
  }

  void _clearSelection() {
    // Pulisci i controller
    for (var controller in _paginaControllers) controller.dispose();
    for (var controller in _pagDocControllers) controller.dispose();
    for (var controller in _titoloControllers) controller.dispose();
    for (var focusNode in _paginaFocusNodes) focusNode.dispose();
    for (var focusNode in _pagDocFocusNodes) focusNode.dispose();
    for (var focusNode in _titoloFocusNodes) focusNode.dispose();

    setState(() {
      _selectedPdf = null;
      _extractedData.clear();
      _csvMode = 'vuoto';
      _status = 'Pronto';
      _currentPdfPage = 1;
      _isPdfExpanded = false;
      _pdfRebuildKey++;
      _archivioVolume = '';

      // Pulisci le liste
      _braniVolume.clear();
      _paginaControllers.clear();
      _pagDocControllers.clear();
      _titoloControllers.clear();
      _paginaFocusNodes.clear();
      _pagDocFocusNodes.clear();
      _titoloFocusNodes.clear();
    });
  }

  void _applicaCampiVolumeATutti() {
    if (_braniVolume.isEmpty) return;

    final volumeAutore = _braniVolume[0].autore;
    final volumeStrumento = _braniVolume[0].strumento;
    final volumeArchivio = _braniVolume[0].archivio;

    setState(() {
      for (int i = 1; i < _braniVolume.length; i++) {
        if (volumeAutore.isNotEmpty) _braniVolume[i].autore = volumeAutore;
        if (volumeStrumento.isNotEmpty) _braniVolume[i].strumento = volumeStrumento;
        if (volumeArchivio.isNotEmpty) _braniVolume[i].archivio = volumeArchivio;
      }
      _status = 'Campi del Volume applicati a tutti i brani';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Autore e Strumento del Volume applicati a tutti i brani'),
        backgroundColor: Colors.purple,
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _aggiungiRiga() {
    setState(() {
      final nuovoBrano = BranoVolume(
        numero: _braniVolume.length + 1,
        tipoDocu: 'B',
        numPag: '',
        titolo: '',
      );

      // Copia Autore e Strumento dal Volume se esistono
      if (_braniVolume.isNotEmpty) {
        nuovoBrano.autore = _braniVolume[0].autore;
        nuovoBrano.strumento = _braniVolume[0].strumento;
        nuovoBrano.archivio = _braniVolume[0].archivio;
      }

      _braniVolume.add(nuovoBrano);
      _paginaControllers.add(TextEditingController(text: ''));
      _pagDocControllers.add(TextEditingController(text: ''));
      _titoloControllers.add(TextEditingController(text: ''));
      _paginaFocusNodes.add(FocusNode());
      _pagDocFocusNodes.add(FocusNode());
      _titoloFocusNodes.add(FocusNode());

      _status = 'Aggiunto brano ${_braniVolume.length}';
    });
  }

  void _rimuoviRiga(int index) {
    // Impedisci la rimozione del Volume (indice 0)
    if (index == 0 || _braniVolume.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Il Volume non può essere rimosso'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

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

      // Riaggiorna numeri
      for (int i = 0; i < _braniVolume.length; i++) {
        _braniVolume[i].numero = i + 1;
      }

      _status = 'Brano rimosso - Totale: ${_braniVolume.length}';
    });
  }

  void _inserisciRigaDopo(int index) {
    setState(() {
      final nuovoBrano = BranoVolume(
        numero: _braniVolume.length + 1,
        tipoDocu: 'B',
        numPag: '',
        titolo: '',
      );

      _braniVolume.insert(index + 1, nuovoBrano);

      _paginaControllers.insert(index + 1, TextEditingController(text: ''));
      _pagDocControllers.insert(index + 1, TextEditingController(text: ''));
      _titoloControllers.insert(index + 1, TextEditingController(text: ''));
      _paginaFocusNodes.insert(index + 1, FocusNode());
      _pagDocFocusNodes.insert(index + 1, FocusNode());
      _titoloFocusNodes.insert(index + 1, FocusNode());

      // Riaggiorna numeri
      for (int i = 0; i < _braniVolume.length; i++) {
        _braniVolume[i].numero = i + 1;
      }

      _status = 'Inserita nuova riga dopo la posizione ${index + 1}';
    });
  }

  void _azioneGenerica(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Azioni aggiuntive'),
        content: Text('Azioni per il brano: ${_braniVolume[index].titolo}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annulla'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _braniVolume[index].autore = _braniVolume[0].autore;
                _braniVolume[index].strumento = _braniVolume[0].strumento;
              });
              Navigator.pop(context);
            },
            child: const Text('Applica Volume'),
          ),
        ],
      ),
    );
  }

  Future<void> _extractSummary() async {
    if (_selectedPdf == null) {
      print('❌ Nessun PDF selezionato');
      return;
    }

    print('🔍 Inizio analisi PDF: ${_selectedPdf!.path}');
    print('📊 Modalità analisi: $_csvMode');
    print('📄 Servizio PDF inizializzato: ${_pdfAnalyzerService != null}');

    setState(() {
      _isProcessing = true;
      _status = 'Analisi approfondita in corso...';
      _extractedData.clear();
    });

    try {
      final result = await _pdfAnalyzerService.analyzePdf(
        pdfFile: _selectedPdf!,
        analysisMode: _csvMode,
        onProgress: (progress) {
          print('📈 Progresso: $progress');
          if (mounted) {
            setState(() {
              _status = progress;
            });
          }
        },
      );

      print('✅ Risultato analisi: ${result['successo']}');
      print('📋 Sezioni trovate: ${result['sezioni']?.length ?? 0}');

      if (result['successo'] == true) {
        final sections = result['sezioni'] as List<Map<String, dynamic>>;
        setState(() {
          _extractedData = sections;
          _status = '✓ Analisi completata! Trovati ${sections.length} brani.';
        });

        // Mostra debug dettagliato
        for (int i = 0; i < sections.length && i < 5; i++) {
          print('📖 Brano ${i + 1}: ${sections[i]['titolo']} - Pag. ${sections[i]['pagina']}');
        }

        _showDetailedReport(result);

        final htmlContent = await _pdfAnalyzerService.generateHtmlOutline(sections);
        if (htmlContent != null) {
          await _saveHtmlPreview(htmlContent);
        }
      } else {
        print('❌ Errore analisi: ${result['errore']}');
        setState(() => _status = '❌ ${result['errore']}');
      }
    } catch (e, stack) {
      print('❌ Errore durante l\'analisi: $e');
      print('📋 Stack trace: $stack');
      setState(() => _status = '❌ Errore durante l\'analisi: $e');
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

        for (int i = 0; i < _braniVolume.length && i < 15; i++) {
          setState(() {
            _braniVolume[i].numPag = '';
            _braniVolume[i].numOrig = '';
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
        for (int i = 1; i < csvData.length && i < 100; i++) {
          final row = csvData[i];
          if (row.length >= 3 && righeImportate < 15) {
            setState(() {
              _braniVolume[righeImportate].numPag = row[0].toString();
              _braniVolume[righeImportate].numOrig = row[1].toString();
              _braniVolume[righeImportate].titolo = row[2].toString();
              _paginaControllers[righeImportate].text = row[0].toString();
              _pagDocControllers[righeImportate].text = row[1].toString();
              _titoloControllers[righeImportate].text = row[2].toString();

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
      final braniConDati = _braniVolume.where((brano) =>
      brano.numPag.isNotEmpty || brano.titolo.isNotEmpty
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
      csvData.add(['numPag', 'numOrig', 'TitoloBrano', 'Autore', 'Strumento', 'Archivio', 'Volume', 'DataCreazione', 'tipoDocu']);

      for (final brano in braniConDati) {
        csvData.add([
          brano.numPag,
          brano.numOrig,
          brano.titolo,
          brano.autore,
          brano.strumento,
          brano.archivio,
          _selectedPdf?.path.split('/').last ?? 'Sconosciuto',
          DateTime.now().toIso8601String(),
          brano.tipoDocu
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

    int righeImportate = 0;
    for (final item in _extractedData) {
      final indexVuota = _braniVolume.indexWhere((brano) =>
      brano.numPag.isEmpty && brano.titolo.isEmpty
      );

      if (indexVuota != -1 && righeImportate < 50) {
        setState(() {
          _braniVolume[indexVuota].numPag = item['pagina'].toString();
          _braniVolume[indexVuota].titolo = item['titolo'].toString();
          _paginaControllers[indexVuota].text = item['pagina'].toString();
          _titoloControllers[indexVuota].text = item['titolo'].toString();

          if (_braniVolume.isNotEmpty) {
            _braniVolume[indexVuota].autore = _braniVolume[0].autore;
            _braniVolume[indexVuota].strumento = _braniVolume[0].strumento;
            _braniVolume[indexVuota].archivio = _braniVolume[0].archivio;
          }

          righeImportate++;
        });
      } else if (righeImportate < 50) {
        _aggiungiRiga();
        final ultimoIndex = _braniVolume.length - 1;
        setState(() {
          _braniVolume[ultimoIndex].numPag = item['pagina'].toString();
          _braniVolume[ultimoIndex].titolo = item['titolo'].toString();
          _paginaControllers[ultimoIndex].text = item['pagina'].toString();
          _titoloControllers[ultimoIndex].text = item['titolo'].toString();

          if (_braniVolume.isNotEmpty) {
            _braniVolume[ultimoIndex].autore = _braniVolume[0].autore;
            _braniVolume[ultimoIndex].strumento = _braniVolume[0].strumento;
            _braniVolume[ultimoIndex].archivio = _braniVolume[0].archivio;
          }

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
    brano.numPag.isEmpty && brano.titolo.isEmpty
    );

    if (indexVuota != -1) {
      setState(() {
        _braniVolume[indexVuota].numPag = sezione['pagina'].toString();
        _braniVolume[indexVuota].titolo = sezione['titolo'].toString();
        _paginaControllers[indexVuota].text = sezione['pagina'].toString();
        _titoloControllers[indexVuota].text = sezione['titolo'].toString();

        if (_braniVolume.isNotEmpty) {
          _braniVolume[indexVuota].autore = _braniVolume[0].autore;
          _braniVolume[indexVuota].strumento = _braniVolume[0].strumento;
          _braniVolume[indexVuota].archivio = _braniVolume[0].archivio;
        }
      });
    } else {
      _aggiungiRiga();
      final ultimoIndex = _braniVolume.length - 1;
      setState(() {
        _braniVolume[ultimoIndex].numPag = sezione['pagina'].toString();
        _braniVolume[ultimoIndex].titolo = sezione['titolo'].toString();
        _paginaControllers[ultimoIndex].text = sezione['pagina'].toString();
        _titoloControllers[ultimoIndex].text = sezione['titolo'].toString();

        if (_braniVolume.isNotEmpty) {
          _braniVolume[ultimoIndex].autore = _braniVolume[0].autore;
          _braniVolume[ultimoIndex].strumento = _braniVolume[0].strumento;
          _braniVolume[ultimoIndex].archivio = _braniVolume[0].archivio;
        }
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

  // METODI HELPER
  String _getCsvModeLabel(String mode) {
    switch (mode) {
      case 'catalogo': return 'Dal catalogo DB';
      case 'autonomo': return 'Autonomo';
      case 'vuoto': return 'Vuoto da digitare';
      case 'analizza': return 'Analizza PDF';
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
    final report = analysisResult['report'] ?? 'Nessun report disponibile';
    final sections = analysisResult['sezioni'] as List<Map<String, dynamic>>;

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

  // WIDGET PER LA LISTA DI EDITING (già unificato ma incluso per completezza)
  Widget _buildEditingStyleList() {
    final isMobile = MediaQuery.of(context).size.width < 768;
    final rowHeight = isMobile ? 24.0 : 26.0;

    // Controlla se le liste sono vuote
    if (_braniVolume.isEmpty || _paginaControllers.isEmpty) {
      return Card(
        elevation: 2,
        margin: const EdgeInsets.all(8),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Center(
            child: Text(
              'Nessun dato disponibile. Seleziona un PDF.',
              style: TextStyle(
                fontSize: isMobile ? 12 : 14,
                color: Colors.grey,
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 2,
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'SOMMARIO DEL VOLUME',
                    style: TextStyle(
                      fontSize: isMobile ? 12 : 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal[800],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.teal.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${_braniVolume.length} elementi',
                      style: TextStyle(
                        fontSize: isMobile ? 10 : 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.teal[800],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // TITOLI COLONNE COMPATTI
            Container(
              height: rowHeight,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(3),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 35,
                    child: const Text(
                      'TIPO',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 2),

                  SizedBox(
                    width: 45,
                    child: const Text(
                      'PAG.',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 2),

                  Expanded(
                    flex: 4,
                    child: const Text(
                      'TITOLO',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),

                  SizedBox(
                    width: 120,
                    child: const Text(
                      'AUTORE',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),

                  SizedBox(
                    width: 80,
                    child: const Text(
                      'STRUMENTO',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),

                  SizedBox(
                    width: 80,
                    child: const Text(
                      'AZIONI',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 2),

            // LISTA RIGHE COMPATTE CON ALTEZZA UNIFORME
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: isMobile ? 250.0 : 350.0),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _braniVolume.length,
                itemBuilder: (context, index) {
                  // Controlla sicurezza per evitare RangeError
                  if (index >= _braniVolume.length ||
                      index >= _paginaControllers.length ||
                      index >= _titoloControllers.length) {
                    return Container(
                      height: rowHeight,
                      color: Colors.red[50],
                      child: Center(
                        child: Text(
                          'Errore: indice $index fuori range',
                          style: const TextStyle(fontSize: 10, color: Colors.red),
                        ),
                      ),
                    );
                  }

                  return Container(
                    height: rowHeight,
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: Colors.grey.shade200, width: 0.3)),
                      color: index.isEven ? Colors.white : Colors.grey.shade50,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        // TIPO DOCU
                        SizedBox(
                          width: 35,
                          height: rowHeight - 4,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _braniVolume[index].tipoDocu == 'V'
                                  ? Colors.blue.shade50
                                  : Colors.green.shade50,
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(
                                color: _braniVolume[index].tipoDocu == 'V'
                                    ? Colors.blue.shade200
                                    : Colors.green.shade200,
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              _braniVolume[index].tipoDocu,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _braniVolume[index].tipoDocu == 'V'
                                    ? Colors.blue.shade800
                                    : Colors.green.shade800,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 2),

                        // NUM PAG
                        SizedBox(
                          width: 45,
                          height: rowHeight - 4,
                          child: TextField(
                            controller: _paginaControllers[index],
                            focusNode: _paginaFocusNodes[index],
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal,
                              height: 1.0,
                            ),
                            decoration: InputDecoration(
                              hintText: 'pag',
                              hintStyle: const TextStyle(fontSize: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(2),
                                borderSide: const BorderSide(color: Colors.grey, width: 0.3),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
                              isDense: true,
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (value) => _braniVolume[index].numPag = value,
                          ),
                        ),

                        const SizedBox(width: 4),

                        // TITOLO
                        Expanded(
                          flex: 4,
                          child: SizedBox(
                            height: rowHeight - 4,
                            child: TextField(
                              controller: _titoloControllers[index],
                              focusNode: _titoloFocusNodes[index],
                              style: const TextStyle(fontSize: 10, height: 1.0),
                              decoration: InputDecoration(
                                hintText: _braniVolume[index].tipoDocu == 'V' ? 'Volume...' : 'Brano...',
                                hintStyle: const TextStyle(fontSize: 9),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide: const BorderSide(color: Colors.grey, width: 0.3),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                                isDense: true,
                              ),
                              onChanged: (value) => _braniVolume[index].titolo = value,
                            ),
                          ),
                        ),

                        const SizedBox(width: 4),

                        // AUTORE
                        SizedBox(
                          width: 120,
                          height: rowHeight - 4,
                          child: _buildAutoreDropdownCompact(
                            value: _braniVolume[index].autore,
                            isMobile: isMobile,
                            onChanged: (value) {
                              setState(() {
                                _braniVolume[index].autore = value ?? '';
                              });
                            },
                          ),
                        ),

                        const SizedBox(width: 4),

                        // STRUMENTO
                        SizedBox(
                          width: 80,
                          height: rowHeight - 4,
                          child: _buildStrumentoAutocompleteCompact(
                            value: _braniVolume[index].strumento,
                            isMobile: isMobile,
                            onChanged: (value) {
                              setState(() {
                                _braniVolume[index].strumento = value ?? '';
                              });
                            },
                          ),
                        ),

                        const SizedBox(width: 4),

                        // AZIONI
                        SizedBox(
                          width: 80,
                          height: rowHeight - 4,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (index > 0)
                                IconButton(
                                  icon: Icon(
                                    Icons.picture_as_pdf,
                                    size: 12,
                                    color: _braniVolume[index].numPag.trim().isNotEmpty
                                        ? Colors.teal
                                        : Colors.grey,
                                  ),
                                  onPressed: _braniVolume[index].numPag.trim().isNotEmpty
                                      ? () => _openInPdf(index)
                                      : null,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 12, minHeight: 12),
                                  tooltip: 'Vai a pagina',
                                ),

                              IconButton(
                                icon: const Icon(Icons.delete, size: 12, color: Colors.red),
                                onPressed: index == 0 ? null : () => _rimuoviRiga(index),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 12, minHeight: 12),
                                tooltip: index == 0 ? 'Non cancellabile (Volume)' : 'Cancella',
                              ),

                              IconButton(
                                icon: const Icon(Icons.add, size: 12, color: Colors.green),
                                onPressed: () => _inserisciRigaDopo(index),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 12, minHeight: 12),
                                tooltip: 'Inserisci riga',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _buildResponsiveButton(
                    icon: Icons.add,
                    label: 'NUOVO BRANO',
                    color: Colors.teal,
                    onPressed: _aggiungiRiga,
                    isMobile: isMobile,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAutoreDropdownCompact({
    required String value,
    required bool isMobile,
    required Function(String?) onChanged,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Autocomplete<String>(
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return const Iterable<String>.empty();
            }
            return _autoriList.where((option) =>
                option.toLowerCase().contains(textEditingValue.text.toLowerCase())
            );
          },
          onSelected: onChanged,
          fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
            if (value.isNotEmpty && textEditingController.text.isEmpty) {
              textEditingController.text = value;
            }

            return TextField(
              controller: textEditingController,
              focusNode: focusNode,
              onChanged: (newValue) {
                if (!_autoriList.contains(newValue)) {
                  onChanged(newValue);
                }
              },
              style: const TextStyle(fontSize: 9, height: 1.0),
              decoration: const InputDecoration(
                hintText: 'Autore...',
                hintStyle: TextStyle(fontSize: 8),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 2, vertical: 0),
                isDense: true,
                isCollapsed: true,
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 2.0,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 100),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (context, i) {
                        final option = options.elementAt(i);
                        return Container(
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              option,
                              style: const TextStyle(fontSize: 9),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStrumentoAutocompleteCompact({
    required String value,
    required bool isMobile,
    required Function(String?) onChanged,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Autocomplete<String>(
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return const Iterable<String>.empty();
            }
            return _strumentiList.where((option) =>
                option.toLowerCase().contains(textEditingValue.text.toLowerCase())
            );
          },
          onSelected: onChanged,
          fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
            if (value.isNotEmpty && textEditingController.text.isEmpty) {
              textEditingController.text = value;
            }

            return TextField(
              controller: textEditingController,
              focusNode: focusNode,
              onChanged: (newValue) {
                if (!_strumentiList.contains(newValue)) {
                  onChanged(newValue);
                }
              },
              style: const TextStyle(fontSize: 9, height: 1.0),
              decoration: const InputDecoration(
                hintText: '🎵',
                hintStyle: TextStyle(fontSize: 8),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 2, vertical: 0),
                isDense: true,
                isCollapsed: true,
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 2.0,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 100),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (context, i) {
                        final option = options.elementAt(i);
                        return Container(
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              option,
                              style: const TextStyle(fontSize: 9),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class BranoVolume {
  int numero;
  String tipoDocu;
  String numPag;
  String numOrig;
  String titolo;
  String autore;
  String strumento;
  String archivio;

  BranoVolume({
    required this.numero,
    this.tipoDocu = '',
    this.numPag = '',
    this.numOrig = '',
    this.titolo = '',
    this.autore = '',
    this.strumento = '',
    this.archivio = '',
  });
}