// lib/screens/produci_sommario_pdf_screen.dart - VERSIONE COMPLETA CON MODALITÀ AUTONOMO
import 'dart:io';
import 'dart:convert' as convert;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import '../services/database_service.dart';
import './widgets/pdf_viewer_sf_widget.dart';
import '../services/pdf_analyzer_service.dart';

// 👇 AGGIUNGI ENUM PER LE SORGENTI
enum PlaylistSource {
  manual,    // Inserimento manuale
  file,      // Da file CSV/TXT (Autonomo)
  catalogo,  // Dal catalogo DB
  analizza,  // Analisi PDF
}

class ProduciSommarioPdfScreen extends StatefulWidget {
  const ProduciSommarioPdfScreen({super.key});

  @override
  State<ProduciSommarioPdfScreen> createState() => _ProduciSommarioPdfScreenState();
}

class _ProduciSommarioPdfScreenState extends State<ProduciSommarioPdfScreen> {
  // 👇 VARIABILI ESISTENTI
  bool _isProcessing = false;
  String _status = 'Pronto';
  File? _selectedPdf;
  List<Map<String, dynamic>> _extractedData = [];
  String _csvMode = 'vuoto';
  double _sommarioHeight = 400.0;
  int _currentPdfPage = 1;
  bool _showPdfViewer = true;
  bool _isPdfExpanded = false;
  int _pdfRebuildKey = 0;
  List<String> _volumesFromCatalog = [];
  List<String> _selectedVolumesForImport = [];
  List<String> _filteredVolumesForSommario = [];
  String _selectedVolumeForImport = '';
  final TextEditingController _volumeSearchController = TextEditingController();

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

  // 👇 VARIABILI PER MODALITÀ AUTONOMO
  PlaylistSource _selectedSource = PlaylistSource.manual;
  File? _selectedPlaylistFile;
  Map<String, String> _columnMapping = {};
  List<String> _availableColumns = [];
  bool _showColumnMapping = false;

  @override
  void initState() {
    super.initState();
    _databaseService = DatabaseService();
    _pdfAnalyzerService = PdfAnalyzerService();
    _pdfAnalyzerService.initialize();
    _caricaDatiDaDB();
  }

  // 👇 METODO PER INFO FILE
  String _getFileInfoText() {
    if (_selectedPlaylistFile == null) return 'Nessun file selezionato';

    try {
      final file = _selectedPlaylistFile!;
      if (!file.existsSync()) return 'File non trovato';

      final sizeInKB = file.lengthSync() / 1024;
      final lines = file.readAsLinesSync().length;

      return '${file.path.split('/').last} (${sizeInKB.toStringAsFixed(1)} KB, $lines righe)';
    } catch (e) {
      return 'Errore lettura file';
    }
  }

  void _addConsoleOutput(String message) {
    final timestamp = DateTime.now().toString().split(' ')[1].substring(0, 12);
    debugPrint('[$timestamp] $message');
  }

  Future<void> _importaDaCsvFile(File csvFile) async {
    int numPagIndex = -1;
    int numOrigIndex = -1;
    int titoloIndex = -1;
    int autoreIndex = -1;
    int strumentoIndex = -1;
    int archivioIndex = -1;

    try {
      final csvString = await csvFile.readAsString();
      final csvData = const CsvToListConverter().convert(csvString);

      if (csvData.length < 2) {
        throw Exception('CSV contiene solo header o è vuoto');
      }

      final header = csvData[0].map((h) => h.toString().trim()).toList();

      final archivioVariants = [
        'ArchivioProvenienza',
        'archivio',
        'Archivio',
        'Provenienza',
        'Collezione',
      ];

      for (final variant in archivioVariants) {
        final index = header.indexWhere((h) =>
        h.toLowerCase() == variant.toLowerCase());
        if (index != -1) {
          archivioIndex = index;
          debugPrint('✅ Trovato campo archivio come "$variant" all\'indice $index');
          break;
        }
      }

      if (archivioIndex == -1) {
        debugPrint('⚠️ Campo archivio non trovato. Header: $header');
        archivioIndex = header.length - 1;
      }

      numPagIndex = _trovaIndiceColonna(header, ['numpag', 'num pag', 'pagina', 'pag']);
      numOrigIndex = _trovaIndiceColonna(header, ['numorig', 'num orig', 'originale', 'orig']);
      titoloIndex = _trovaIndiceColonna(header, ['titolo', 'titolo brano', 'brano', 'nome']);
      autoreIndex = _trovaIndiceColonna(header, ['autore']);
      strumentoIndex = _trovaIndiceColonna(header, ['strumento', 'strumenti']);

      debugPrint('🎯 Mappatura colonne:');
      debugPrint('   - numPag ($numPagIndex): ${numPagIndex != -1 ? header[numPagIndex] : "NON TROVATO"}');
      debugPrint('   - numOrig ($numOrigIndex): ${numOrigIndex != -1 ? header[numOrigIndex] : "NON TROVATO"}');
      debugPrint('   - titolo ($titoloIndex): ${titoloIndex != -1 ? header[titoloIndex] : "NON TROVATO"}');
      debugPrint('   - autore ($autoreIndex): ${autoreIndex != -1 ? header[autoreIndex] : "NON TROVATO"}');
      debugPrint('   - strumento ($strumentoIndex): ${strumentoIndex != -1 ? header[strumentoIndex] : "NON TROVATO"}');
      debugPrint('   - archivio ($archivioIndex): ${archivioIndex != -1 ? header[archivioIndex] : "NON TROVATO"}');

      int righeImportate = 0;

      for (int i = 1; i < csvData.length; i++) {
        final row = csvData[i];

        final numPag = _getValue(row, numPagIndex, '');
        final numOrig = _getValue(row, numOrigIndex, '');
        final titolo = _getValue(row, titoloIndex, '');
        final autore = _getValue(row, autoreIndex, '');
        final strumento = _getValue(row, strumentoIndex, '');
        final archivio = _getValue(row, archivioIndex, '');

        if (i <= 3) {
          debugPrint('📝 Riga $i: "$titolo" | Pag: $numPag | Archivio: $archivio');
        }

        if (numPag.isEmpty && titolo.isEmpty && i > 1) continue;

        int targetIndex;
        if (righeImportate < _braniVolume.length - 1) {
          targetIndex = righeImportate + 1;
        } else {
          _aggiungiRiga();
          targetIndex = _braniVolume.length - 1;
        }

        setState(() {
          _braniVolume[targetIndex].numPag = numPag;
          _braniVolume[targetIndex].numOrig = numOrig;
          _braniVolume[targetIndex].titolo = titolo;
          _braniVolume[targetIndex].autore = autore;
          _braniVolume[targetIndex].strumento = strumento;
          _braniVolume[targetIndex].archivio = archivio;

          _paginaControllers[targetIndex].text = numPag;
          _pagDocControllers[targetIndex].text = numOrig;
          _titoloControllers[targetIndex].text = titolo;

          righeImportate++;
        });

        if (righeImportate % 50 == 0 && righeImportate > 0) {
          debugPrint('📊 Importate $righeImportate righe...');
        }
      }

      debugPrint('✅ Importate $righeImportate righe dal CSV');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Importati $righeImportate brani dal catalogo'),
          backgroundColor: Colors.green,
        ),
      );

    } catch (e, stack) {
      debugPrint('❌ Errore importazione CSV: $e');
      debugPrint('🔍 Stack trace: $stack');
      rethrow;
    }
  }

  int _trovaIndiceColonna(List<String> header, List<String> nomiPossibili) {
    for (final nome in nomiPossibili) {
      final index = header.indexWhere((h) =>
          h.toLowerCase().contains(nome.toLowerCase()));
      if (index != -1) return index;
    }
    return -1;
  }

  String _getValue(List<dynamic> row, int index, String defaultValue) {
    if (index >= 0 && index < row.length && row[index] != null) {
      return row[index].toString().trim();
    }
    return defaultValue;
  }


  Future<void> _pulisciCacheSommario(Directory cacheDir) async {
    try {
      final files = await cacheDir.list().toList();
      final csvFiles = files.whereType<File>().where((f) => f.path.endsWith('.csv')).toList();

      if (csvFiles.length > 10) {
        csvFiles.sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));

        for (int i = 10; i < csvFiles.length; i++) {
          await csvFiles[i].delete();
        }
      }
    } catch (e) {
      debugPrint('Errore pulizia cache: $e');
    }
  }

  Future<void> _aggiornaListeDaVolumeImportato() async {
    final autoriSet = <String>{};
    final strumentiSet = <String>{};
    final archiviSet = <String>{};

    for (final brano in _braniVolume) {
      if (brano.autore.isNotEmpty) autoriSet.add(brano.autore);
      if (brano.strumento.isNotEmpty) strumentiSet.add(brano.strumento);
      if (brano.archivio.isNotEmpty) archiviSet.add(brano.archivio);
    }

    setState(() {
      for (final autore in autoriSet) {
        if (!_autoriList.contains(autore)) {
          _autoriList.add(autore);
        }
      }

      for (final strumento in strumentiSet) {
        if (!_strumentiList.contains(strumento)) {
          _strumentiList.add(strumento);
        }
      }

      for (final archivio in archiviSet) {
        if (!_archiviList.contains(archivio)) {
          _archiviList.add(archivio);
        }
      }

      _autoriList.sort();
      _strumentiList.sort();
      _archiviList.sort();
    });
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

    } catch (e) {
      debugPrint('❌ Errore caricamento dati da DatabaseService: $e');

      _autoriList = ['', 'Anonimo', 'Autore Sconosciuto'];
      _strumentiList = ['', 'Pianoforte', 'Violino', 'Violoncello'];
      _archiviList = ['', 'Biblioteca Nazionale Centrale'];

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

      final risultati = await _databaseService.searchFTS(volumeName);

      if (risultati.isNotEmpty) {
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

          _status = '✓ Catalogo DB: trovati ${risultati.length} corrispondenze';
        });

      } else {
        setState(() {
          _status = '⚠️ Nessuna corrispondenza trovata nel catalogo DB';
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

        _status = '✓ Valori completi caricati';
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
        title: _selectedPdf != null
            ? SelectableText(
          'Costruzione Sommario del File: ${_selectedPdf!.path.split('/').last}',
          style: TextStyle(fontSize: isMobile ? 10 : 12),
          maxLines: 1,
        )
            : const Text('Costruzione Sommario da PDF'),
        backgroundColor: Colors.blueGrey,
        foregroundColor: Colors.black,
        actions: [
          if (_selectedPdf != null) ...[
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _selectPdfFile,
              tooltip: 'Cambia PDF',
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _clearSelection,
              tooltip: 'Chiudi PDF',
            ),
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
          ],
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
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: _selectPdfFile,
                            icon: const Icon(Icons.attach_file),
                            label: const Text('SELEZIONA PDF'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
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
        child: const Center(child: Text('Nessun PDF selezionato')),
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
          child: _buildResizableLayout(isTablet),
        ),
      ),
    );
  }

  Widget _buildResizableLayout(bool isTablet) {
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: Column(
                children: [
                  const SizedBox(height: 4.0),
                  _buildCampiVolumeEAnalisi(),
                  const SizedBox(height: 4.0),
                  _buildSourceSelectorCard(isMobile),
                  const SizedBox(height: 4.0),
                  _buildStatusEBraniActions(),
                  const SizedBox(height: 4.0),
                  if (_extractedData.isNotEmpty) _buildRisultatiCard(),
                ],
              ),
            ),
          ),
        ),

        if (!isMobile)
          MouseRegion(
            cursor: SystemMouseCursors.resizeRow,
            child: GestureDetector(
              onVerticalDragUpdate: (details) {
                setState(() {
                  _sommarioHeight -= details.delta.dy * 0.5;
                  _sommarioHeight = _sommarioHeight.clamp(200.0, 600.0);
                });
              },
              child: Container(
                height: 6.0,
                color: Colors.teal.withOpacity(0.3),
                child: Center(
                  child: Container(
                    height: 2.0,
                    width: 40.0,
                    color: Colors.teal,
                  ),
                ),
              ),
            ),
          ),

        Container(
          height: isMobile ? null : _sommarioHeight,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: _buildEditingStyleList(),
            ),
          ),
        ),
      ],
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
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  'Pag. $_currentPdfPage',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
          Expanded(
            child: PdfViewerSfWidget(
              key: ValueKey('pdf_viewer_mobile_$_pdfRebuildKey'),
              pdfPath: _selectedPdf!.path,
              title: _selectedPdf!.path.split('/').last,
              initialPage: _currentPdfPage,
              backgroundColor: Colors.grey[900],
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildMobileControls() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          children: [
            const SizedBox(height: 4.0),
            _buildCampiVolumeEAnalisi(),
            const SizedBox(height: 4.0),
            _buildSourceSelectorCard(true),
            const SizedBox(height: 4.0),
            _buildStatusEBraniActions(),
            const SizedBox(height: 4.0),
            _buildEditingStyleList(),
            const SizedBox(height: 4.0),
            if (_extractedData.isNotEmpty) _buildRisultatiCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildCampiVolumeEAnalisi() {
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.info, size: isMobile ? 12 : 14, color: Colors.blue),
                SizedBox(width: 4),
                Text(
                  'PROVENIENZA: impostata nelle righe sottostanti',
                  style: TextStyle(
                    fontSize: isMobile ? 9 : 10,
                    color: Colors.grey[700],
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

  // 👇 SOSTITUISCI _buildCsvTypeCard CON _buildSourceSelectorCard
  Widget _buildSourceSelectorCard(bool isMobile) {
    return Card(
      elevation: isMobile ? 1 : 1,
      margin: isMobile ? const EdgeInsets.all(1) : const EdgeInsets.all(4),
      child: Padding(
        padding: isMobile ? const EdgeInsets.all(4.0) : const EdgeInsets.all(4.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 👇 SEZIONE RICERCA VOLUME (solo in modalità catalogo)
            if (_selectedSource == PlaylistSource.catalogo)
              Column(
                children: [
                  _buildVolumeSearchFromCatalog(isMobile),
                  const SizedBox(height: 4),
                ],
              ),

            // 👇 SEZIONE SELEZIONE FILE (solo in modalità autonomo)
            if (_selectedSource == PlaylistSource.file)
              Column(
                children: [
                  _buildFileSelectorSection(isMobile),
                  const SizedBox(height: 4),
                ],
              ),

            Text('FONTE DATI:', style: TextStyle(fontSize: isMobile ? 10 : 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),

            Row(
              children: [
                _buildSourceOption('manual', 'MANUALE', Icons.edit, Colors.orange, isMobile),
                SizedBox(width: isMobile ? 2 : 2),
                _buildSourceOption('file', 'AUTONOMO', Icons.upload_file, Colors.green, isMobile),
                SizedBox(width: isMobile ? 2 : 2),
                _buildSourceOption('catalogo', 'CATALOGO', Icons.storage, Colors.blue, isMobile),
                SizedBox(width: isMobile ? 2 : 2),
                _buildSourceOption('analizza', isMobile ? 'ANALIZZA' : 'ANALIZZA PDF', Icons.search, Colors.red, isMobile),
              ],
            ),

            // 👇 SEZIONE MAPPA COLONNE (solo per modalità AUTONOMO con file selezionato)
            if (_selectedSource == PlaylistSource.file &&
                _selectedPlaylistFile != null &&
                _showColumnMapping) ...[
              const SizedBox(height: 8),
              _buildColumnMappingSection(isMobile),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVolumeSearchFromCatalog(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'RICERCA VOLUME NEL CATALOGO:',
          style: TextStyle(
            fontSize: isMobile ? 9 : 10,
            fontWeight: FontWeight.bold,
            color: Colors.blue[800]!,
          ),
        ),
        const SizedBox(height: 2),

        _buildVolumeAutocompleteSingle(isMobile),

        const SizedBox(height: 4),

        if (_selectedVolumeForImport.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              border: Border.all(color: Colors.green.shade200),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Volume selezionato: $_selectedVolumeForImport',
                    style: TextStyle(fontSize: isMobile ? 9 : 10),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 14),
                  onPressed: () {
                    setState(() {
                      _selectedVolumeForImport = '';
                    });
                  },
                ),
              ],
            ),
          ),

        if (_selectedVolumeForImport.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: SizedBox(
              width: double.infinity,
              child: _buildResponsiveButton(
                icon: Icons.download,
                label: isMobile ? 'IMPORTA VOLUME' : 'IMPORTA VOLUME SELEZIONATO',
                color: Colors.blue,
                onPressed: () => _importaVolumeDalCatalogo(),
                isMobile: isMobile,
              ),
            ),
          ),
      ],
    );
  }

  // 👇 NUOVO: WIDGET PER SELEZIONE FILE AUTONOMO
  Widget _buildFileSelectorSection(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SELEZIONA FILE LISTA BRANI:',
          style: TextStyle(
            fontSize: isMobile ? 9 : 10,
            fontWeight: FontWeight.bold,
            color: Colors.green[800],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Formati supportati: CSV, TXT (UTF-8 o ANSI)',
          style: TextStyle(
            fontSize: isMobile ? 7 : 8,
            color: Colors.grey[600],
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: 4),

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.attach_file, size: 12),
                label: Text(
                  _selectedPlaylistFile?.path.split('/').last ??
                      'Carica file CSV o TXT...',
                  style: TextStyle(fontSize: isMobile ? 9 : 10),
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: _selectPlaylistFile,
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 6 : 8,
                    vertical: isMobile ? 4 : 6,
                  ),
                  side: BorderSide(color: Colors.green),
                ),
              ),
            ),
            if (_selectedPlaylistFile != null) ...[
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.close, size: 14),
                onPressed: () {
                  setState(() {
                    _selectedPlaylistFile = null;
                    _columnMapping.clear();
                    _showColumnMapping = false;
                    _status = 'File rimosso';
                  });
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              ),
            ],
          ],
        ),

        if (_selectedPlaylistFile != null) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.green[100]!, width: 1),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 12, color: Colors.green[800]),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _getFileInfoText(),
                    style: TextStyle(
                      fontSize: isMobile ? 8 : 9,
                      color: Colors.green[800],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (_selectedPlaylistFile != null) ...[
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: _buildResponsiveButton(
              icon: Icons.import_export,
              label: isMobile ? 'ANALIZZA COLONNE' : 'ANALIZZA E MAPPA COLONNE',
              color: Colors.green,
              onPressed: () => _analyzeFileColumns(),
              isMobile: isMobile,
            ),
          ),
        ],
      ],
    );
  }

  // 👇 NUOVO: WIDGET PER MAPPA COLONNE
  Widget _buildColumnMappingSection(bool isMobile) {
    final requiredFields = ['titolo', 'numero_pagina'];
    final optionalFields = ['numorig', 'autore', 'strumento', 'archivio'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'MAPPA COLONNE:',
          style: TextStyle(
            fontSize: isMobile ? 9 : 10,
            fontWeight: FontWeight.bold,
            color: Colors.purple[800],
          ),
        ),
        const SizedBox(height: 4),

        // Campi obbligatori
        ...requiredFields.map((field) {
          return _buildColumnMappingRow(
            fieldName: field,
            label: _getFieldLabel(field),
            isRequired: true,
            isMobile: isMobile,
          );
        }),

        // Campi opzionali
        ...optionalFields.map((field) {
          return _buildColumnMappingRow(
            fieldName: field,
            label: _getFieldLabel(field),
            isRequired: false,
            isMobile: isMobile,
          );
        }),

        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: _buildResponsiveButton(
            icon: Icons.download,
            label: isMobile ? 'IMPORTA DATI' : 'IMPORTA DATI DAL FILE',
            color: Colors.purple,
            onPressed: () => _loadPlaylistFromFile(),
            isMobile: isMobile,
          ),
        ),
      ],
    );
  }

  // 👇 NUOVO: WIDGET PER RIGA MAPPA COLONNE
  Widget _buildColumnMappingRow({
    required String fieldName,
    required String label,
    required bool isRequired,
    required bool isMobile,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          SizedBox(
            width: isMobile ? 80 : 100,
            child: Text(
              '$label${isRequired ? ' *' : ''}',
              style: TextStyle(
                fontSize: isMobile ? 8 : 9,
                fontWeight: isRequired ? FontWeight.bold : FontWeight.normal,
                color: isRequired ? Colors.red[800] : Colors.grey[800],
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: isMobile ? 24 : 28,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!, width: 0.5),
                borderRadius: BorderRadius.circular(3),
              ),
              child: DropdownButton<String>(
                value: _columnMapping[fieldName] ?? '',
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(
                      '-- Non utilizzare --',
                      style: TextStyle(fontSize: isMobile ? 8 : 9),
                    ),
                  ),
                  ..._availableColumns.map((column) {
                    return DropdownMenuItem(
                      value: column,
                      child: Text(
                        column,
                        style: TextStyle(fontSize: isMobile ? 8 : 9),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                ],
                onChanged: (value) {
                  setState(() {
                    if (value == null || value.isEmpty) {
                      _columnMapping.remove(fieldName);
                    } else {
                      _columnMapping[fieldName] = value;
                    }
                  });
                },
                isExpanded: true,
                underline: const SizedBox(),
                icon: const Icon(Icons.arrow_drop_down, size: 14),
                style: TextStyle(
                  fontSize: isMobile ? 8 : 9,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 👇 HELPER PER ETICHETTE CAMPI
  String _getFieldLabel(String fieldName) {
    switch (fieldName) {
      case 'titolo': return 'Titolo Brano';
      case 'numero_pagina': return 'Numero Pagina';
      case 'numorig': return 'Numero Originale';
      case 'autore': return 'Autore';
      case 'strumento': return 'Strumento';
      case 'archivio': return 'Archivio/Provenienza';
      default: return fieldName.replaceAll('_', ' ').toUpperCase();
    }
  }

  Widget _buildVolumeAutocompleteSingle(bool isMobile) {
    return Autocomplete<String>(
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (textEditingValue.text.length < 2) {
          return const Iterable<String>.empty();
        }

        return _volumesFromCatalog.where((volume) =>
            volume.toLowerCase().contains(textEditingValue.text.toLowerCase()));
      },

      fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
        return TextField(
          controller: textEditingController,
          focusNode: focusNode,
          decoration: InputDecoration(
            hintText: 'Digita nome volume... (min. 2 caratteri)',
            hintStyle: TextStyle(fontSize: isMobile ? 9 : 10),
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search, size: 16),
          ),
          style: TextStyle(fontSize: isMobile ? 10 : 12),
        );
      },

      onSelected: (String selection) {
        setState(() {
          _selectedVolumeForImport = selection;
        });
        _addConsoleOutput('📚 Volume selezionato: "$selection"');
      },

      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4.0,
            child: SizedBox(
              width: 300,
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (BuildContext context, int index) {
                  final option = options.elementAt(index);
                  return ListTile(
                    dense: true,
                    title: Text(
                      option,
                      style: TextStyle(fontSize: isMobile ? 10 : 12),
                    ),
                    onTap: () {
                      onSelected(option);
                    },
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  // 👇 MODIFICA: NUOVO METODO PER SELEZIONE OPZIONE SORGENTE
  Widget _buildSourceOption(String source, String label, IconData icon, Color color, bool isMobile) {
    final sourceMap = {
      'manual': PlaylistSource.manual,
      'file': PlaylistSource.file,
      'catalogo': PlaylistSource.catalogo,
      'analizza': PlaylistSource.analizza,
    };

    final currentSource = sourceMap[source] ?? PlaylistSource.manual;
    final isSelected = _selectedSource == currentSource;

    return Expanded(
      child: GestureDetector(
        onTap: _isProcessing ? null : () async {
          setState(() {
            _selectedSource = currentSource;
            _csvMode = source;
          });

          if (currentSource == PlaylistSource.catalogo) {
            await _caricaVolumiDalCatalogo();
            setState(() {
              _status = 'Modalità Catalogo: cerca e seleziona un volume';
              _selectedVolumeForImport = '';
            });
          } else if (currentSource == PlaylistSource.analizza && _selectedPdf != null) {
            await _extractSummary();
          } else if (currentSource == PlaylistSource.file) {
            setState(() {
              _status = 'Modalità Autonomo: seleziona un file CSV/TXT con la lista brani';
            });
          } else {
            await _caricaTuttiValoriDB();
          }
        },
        child: Container(
          height: isMobile ? 32.0 : 40.0,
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
              Icon(icon, color: isSelected ? color : Colors.grey[600], size: isMobile ? 12 : 14),
              Text(label, style: TextStyle(
                fontSize: isMobile ? 8 : 9,
                fontWeight: FontWeight.bold,
                color: isSelected ? color : Colors.grey[700],
              )),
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
                  SizedBox(width: isMobile ? 12 : 14, height: isMobile ? 12 : 14, child: const CircularProgressIndicator(strokeWidth: 1.5))
                else
                  Icon(Icons.info, color: _status.contains('Errore') ? Colors.red : Colors.blue, size: isMobile ? 12 : 14),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _status,
                    style: TextStyle(fontSize: isMobile ? 9 : 9, color: _status.contains('Errore') ? Colors.red : Colors.grey[700]),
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
                    label: isMobile ? 'Provenienza' : 'Provenienza sui Brani',
                    color: Colors.purple,
                    onPressed: _applicaCampiVolumeATutti,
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
                Text('BRANI TROVATI (ANALISI AUTOMATICA):', style: TextStyle(fontSize: isMobile ? 10 : 10, fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(color: _getCsvModeColor(_csvMode).withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                  child: Text('${_extractedData.length}', style: TextStyle(fontSize: isMobile ? 9 : 9, fontWeight: FontWeight.bold, color: _getCsvModeColor(_csvMode))),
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
                  itemBuilder: (context, index) => _buildBranoAutomatico(_extractedData[index], false, index),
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
            decoration: BoxDecoration(color: Colors.teal.shade50, borderRadius: BorderRadius.circular(2)),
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

  Widget _buildResponsiveButton({required IconData icon, required String label, required Color color, required VoidCallback onPressed, required bool isMobile}) {
    final iconSize = isMobile ? 10.0 : 12.0;
    final fontSize = isMobile ? 8.0 : 9.0;
    final padding = isMobile ? const EdgeInsets.symmetric(vertical: 2, horizontal: 2) : const EdgeInsets.symmetric(vertical: 3, horizontal: 4);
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

        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey[300]!, width: 0.5),
            borderRadius: BorderRadius.circular(4),
            color: Colors.white,
          ),
          child: TextField(
            controller: textEditingController,
            focusNode: focusNode,
            style: TextStyle(
              fontSize: isMobile ? 10 : 11,
              color: Colors.black87,
              height: 1.0,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                fontSize: isMobile ? 9 : 10,
                color: Colors.grey[600],
              ),
              prefixIcon: icon != null
                  ? Icon(icon, size: isMobile ? 12 : 14, color: Colors.grey[600])
                  : null,
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: isMobile ? 6 : 8,
                vertical: isMobile ? 4 : 6,
              ),
              isDense: true,
              isCollapsed: true,
            ),
            maxLines: 1,
          ),
        );
      },

      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 2.0,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: isMobile ? 150 : 200),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final option = options.elementAt(index);
                  return GestureDetector(
                    onTap: () => onSelected(option),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 8 : 12,
                        vertical: isMobile ? 6 : 8,
                      ),
                      decoration: BoxDecoration(
                        border: index < options.length - 1
                            ? Border(bottom: BorderSide(color: Colors.grey[200]!))
                            : null,
                      ),
                      child: Text(
                        option,
                        style: TextStyle(
                          fontSize: isMobile ? 10 : 12,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  void _openInPdf(int index) {
    try {
      final pageText = _braniVolume[index].numPag.trim();
      final page = int.tryParse(pageText);

      if (page != null && page > 0) {
        setState(() {
          _currentPdfPage = page;
          _showPdfViewer = true;
          _pdfRebuildKey++;
        });

        Future.delayed(const Duration(milliseconds: 100), () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Navigazione alla pagina $page...'),
                duration: const Duration(seconds: 1),
                backgroundColor: Colors.blue
            ),
          );
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Pagina non valida. Inserire un numero di pagina.'),
              duration: Duration(seconds: 2),
              backgroundColor: Colors.orange
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Errore in _openInPdf: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Errore: $e'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.red
        ),
      );
    }
  }

  void _allineaNumeriPagina(int index) {
    print('📐 Allinea numeri pagina per indice: $index');

    if (_braniVolume[index].numPag.isNotEmpty) {
      final numPag = _braniVolume[index].numPag;
      String cleaned = numPag.trim();

      if (int.tryParse(cleaned) != null) {
        cleaned = int.parse(cleaned).toString();
      }

      setState(() {
        _braniVolume[index].numPag = cleaned;
        _paginaControllers[index].text = cleaned;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pagina allineata: $cleaned'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _filtraVolumiPerSommario(String query) {
    setState(() {
      _filteredVolumesForSommario = _volumesFromCatalog
          .where((volume) => volume.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  void _pulisciListaPrimaImportazione() {
    if (_braniVolume.isNotEmpty) {
      final volume = _braniVolume[0];

      for (var controller in _paginaControllers) controller.dispose();
      for (var controller in _pagDocControllers) controller.dispose();
      for (var controller in _titoloControllers) controller.dispose();
      for (var focusNode in _paginaFocusNodes) focusNode.dispose();
      for (var focusNode in _pagDocFocusNodes) focusNode.dispose();
      for (var focusNode in _titoloFocusNodes) focusNode.dispose();

      _braniVolume.clear();
      _paginaControllers.clear();
      _pagDocControllers.clear();
      _titoloControllers.clear();
      _paginaFocusNodes.clear();
      _pagDocFocusNodes.clear();
      _titoloFocusNodes.clear();

      _braniVolume.add(volume);
      _paginaControllers.add(TextEditingController(text: volume.numPag));
      _pagDocControllers.add(TextEditingController(text: volume.numOrig));
      _titoloControllers.add(TextEditingController(text: volume.titolo));
      _paginaFocusNodes.add(FocusNode());
      _pagDocFocusNodes.add(FocusNode());
      _titoloFocusNodes.add(FocusNode());
    }
  }

  Future<void> _selectPdfFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], allowMultiple: false);

      if (result != null && result.files.isNotEmpty) {
        final fileName = result.files.first.name.replaceAll('.pdf', '').replaceAll('.PDF', '');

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

        _braniVolume.add(BranoVolume(numero: 1, tipoDocu: 'V', numPag: '0', titolo: fileName));

        for (int i = 0; i < 14; i++) {
          _braniVolume.add(BranoVolume(numero: i + 2, tipoDocu: 'B', numPag: '', titolo: ''));
        }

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
          _selectedSource = PlaylistSource.manual;
        });
      }
    } catch (e) {
      setState(() => _status = 'Errore: $e');
    }
  }

  // 👇 NUOVO: METODO PER SELEZIONARE FILE PLAYLIST (AUTONOMO)
  Future<void> _selectPlaylistFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedPlaylistFile = File(result.files.first.path!);
          _columnMapping.clear();
          _showColumnMapping = false;
          _status = '✅ File selezionato: ${_getFileInfoText()}';
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Errore selezione file: $e';
      });
    }
  }

  // 👇 NUOVO: METODO PER ANALIZZARE COLONNE FILE
  Future<void> _analyzeFileColumns() async {
    if (_selectedPlaylistFile == null) return;

    setState(() {
      _isProcessing = true;
      _status = 'Analisi colonne del file CSV/TXT...';
    });

    try {
      List<String> columns = await _readCsvColumns(_selectedPlaylistFile!.path);

      if (columns.isEmpty) {
        throw Exception('Nessuna colonna trovata nel file. Verifica che il file contenga un\'intestazione.');
      }

      _initializeDefaultMapping(columns);

      setState(() {
        _availableColumns = columns;
        _showColumnMapping = true;
        _status = '✅ Trovate ${columns.length} colonne. Mappa le colonne.';
      });

    } catch (e, stack) {
      debugPrint('❌ Errore analisi colonne: $e\n$stack');
      setState(() {
        _status = '❌ Errore analisi: $e';
        _showColumnMapping = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore analisi file: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // 👇 NUOVO: METODO PER LEGGERE COLONNE CSV
  Future<List<String>> _readCsvColumns(String filePath) async {
    try {
      final file = File(filePath);
      String content = await file.readAsString();

      // Rimuovi BOM se presente (molto comune con CSV da Excel)
      if (content.startsWith('\uFEFF')) {
        content = content.substring(1);
      }

      // Tentativo di correggere encoding errati
      if (content.contains('Ã') || content.contains('©')) {
        final bytes = await file.readAsBytes();
        //content = convert.latin1.decode(bytes, allowInvalid: true); // A
        content = convert.latin1.decode(bytes, allowInvalid: true); // 👈 CAMBIA QUI
      }

      if (content.trim().isEmpty) {
        throw Exception('Il file selezionato è vuoto.');
      }

      List<List<dynamic>> csvData;

      final firstLine = content.split('\n').first;
      final semicolonCount = ';'.allMatches(firstLine).length;
      final tabCount = '\t'.allMatches(firstLine).length;
      final commaCount = ','.allMatches(firstLine).length;

      try {
        if (semicolonCount > commaCount && semicolonCount > tabCount) {
          // CORRETTO: const rimosso
          csvData = CsvToListConverter(fieldDelimiter: ';').convert(content);
        } else if (tabCount > commaCount && tabCount > semicolonCount) {
          // CORRETTO: const rimosso
          csvData = CsvToListConverter(fieldDelimiter: '\t').convert(content);
        } else {
          // CORRETTO: const rimosso
          csvData = CsvToListConverter().convert(content);
        }
      } catch (e) {
        // Fallback aggressivo se tutto il resto fallisce
        csvData = CsvToListConverter(
          shouldParseNumbers: false,
          allowInvalid: true,
          eol: '\n',
        ).convert(content);
      }

      if (csvData.isEmpty) return [];

      // Ritorna le colonne della prima riga (header)
      return csvData[0]
          .map((cell) => cell.toString().trim())
          .where((value) => value.isNotEmpty)
          .toList();

    } catch (e) {
      throw Exception('Errore lettura file CSV/TXT: $e\nAssicurati che il file sia in formato valido.');
    }
  }

  // 👇 NUOVO: INIZIALIZZA MAPPATURA DEFAULT
  void _initializeDefaultMapping(List<String> columns) {
    final defaultMappings = {
      'titolo': ['titolo', 'title', 'nome', 'name', 'brano', 'track', 'canzone', 'song'],
      'numero_pagina': ['pagina', 'page', 'num', 'numero', 'numpag', 'pg', 'p.', 'pag', 'pagine'],
      'numorig': ['numorig', 'originale', 'orig', 'original', 'numero originale', 'original number'],
      'autore': ['autore', 'author', 'artist', 'artista', 'composer', 'compositore', 'creator'],
      'strumento': ['strumento', 'strumenti', 'strumentazione', 'instrument', 'instruments', 'strument'],
      'archivio': ['archivio', 'provenienza', 'archivioprovenienza', 'collection', 'collezione', 'source', 'repository'],
    };

    _columnMapping.clear();

    for (var column in columns) {
      final columnLower = column.toLowerCase();

      for (var mappingKey in defaultMappings.keys) {
        if (defaultMappings[mappingKey]!.any((pattern) => columnLower.contains(pattern))) {
          _columnMapping[mappingKey] = column;
          break;
        }
      }
    }

    if (!_columnMapping.containsKey('titolo') && columns.isNotEmpty) {
      _columnMapping['titolo'] = columns[0];
    }

    if (!_columnMapping.containsKey('numero_pagina')) {
      for (var column in columns) {
        if (column.toLowerCase().contains('num') ||
            column.toLowerCase().contains('pag') ||
            int.tryParse(column) != null) {
          _columnMapping['numero_pagina'] = column;
          break;
        }
      }
      if (!_columnMapping.containsKey('numero_pagina') && columns.length > 1) {
        _columnMapping['numero_pagina'] = columns[1];
      }
    }
  }

  // 👇 NUOVO: METODO PER CARICARE DATI DAL FILE
  Future<void> _loadPlaylistFromFile() async {
    if (_selectedPlaylistFile == null) return;

    final missingRequired = ['titolo', 'numero_pagina']
        .where((field) => !_columnMapping.containsKey(field) || _columnMapping[field]!.isEmpty)
        .toList();

    if (missingRequired.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Campi obbligatori non mappati: ${missingRequired.map((f) => _getFieldLabel(f)).join(', ')}',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _status = 'Importazione dati dal file CSV/TXT...';
    });

    try {
      List<Map<String, dynamic>> items = await _parseCsvFile(_selectedPlaylistFile!.path);

      if (items.isEmpty) {
        throw Exception('Nessun dato valido trovato nel file');
      }

      _pulisciListaPrimaImportazione();

      int braniImportati = 0;

      for (final item in items) {
        if (braniImportati >= 200) break;

        final titolo = item['titolo']?.toString() ?? '';
        final pagina = item['numero_pagina']?.toString() ?? '';

        if (titolo.isEmpty && pagina.isEmpty) continue;

        int targetIndex;
        if (braniImportati < _braniVolume.length - 1) {
          targetIndex = braniImportati + 1;
        } else {
          _aggiungiRiga();
          targetIndex = _braniVolume.length - 1;
        }

        setState(() {
          _braniVolume[targetIndex].titolo = titolo;
          _braniVolume[targetIndex].numPag = pagina;
          _braniVolume[targetIndex].numOrig = item['numorig']?.toString() ?? '';
          _braniVolume[targetIndex].autore = item['autore']?.toString() ?? '';
          _braniVolume[targetIndex].strumento = item['strumento']?.toString() ?? '';
          _braniVolume[targetIndex].archivio = item['archivio']?.toString() ?? '';

          _paginaControllers[targetIndex].text = pagina;
          _titoloControllers[targetIndex].text = titolo;
          _pagDocControllers[targetIndex].text = _braniVolume[targetIndex].numOrig;
        });

        braniImportati++;

        if (braniImportati % 50 == 0) {
          if (mounted) {
            setState(() {
              _status = 'Importazione in corso... $braniImportati righe processate';
            });
          }
        }
      }

      await _aggiornaListeDaVolumeImportato();

      setState(() {
        _status = '✅ Importati $braniImportati brani dal file CSV/TXT';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Importati $braniImportati brani dal file'),
          backgroundColor: Colors.green,
        ),
      );

    } catch (e, stack) {
      debugPrint('❌ Errore importazione file: $e\n$stack');
      setState(() {
        _status = '❌ Errore importazione: $e';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore importazione: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // 👇 NUOVO: METODO PER PARSING CSV
  Future<List<Map<String, dynamic>>> _parseCsvFile(String filePath) async {
    final items = <Map<String, dynamic>>[];

    try {
      final file = File(filePath);
      final content = await file.readAsString();

      // Rimuovi BOM se presente
      String cleanContent = content;
      if (content.startsWith('\uFEFF')) {
        cleanContent = content.substring(1);
      }

      // Gestione encoding problematico
      if (cleanContent.contains('Ã') || cleanContent.contains('©')) {
        final bytes = await file.readAsBytes();
        cleanContent = String.fromCharCodes(bytes);
      }

      final lines = cleanContent.split('\n');
      if (lines.isEmpty) return items;

      // Determina separatore
      final firstLine = lines[0];
      String separator = ',';
      if (firstLine.contains(';') && !firstLine.contains('",')) {
        separator = ';';
      } else if (firstLine.contains('\t')) {
        separator = '\t';
      }

      // 👇 CORREGGI QUI: rimuovi 'const'
      final csvData = CsvToListConverter(
        fieldDelimiter: separator,
        textDelimiter: '"',
        eol: '\n',
        shouldParseNumbers: false,
      ).convert(cleanContent);

      if (csvData.isEmpty) return items;

      final headerRow = csvData[0].map((cell) => cell.toString().trim()).toList();

      // Mappa gli indici delle colonne basati su _columnMapping
      final columnIndices = <String, int>{};
      for (var mapping in _columnMapping.entries) {
        final columnName = mapping.value;
        final index = headerRow.indexWhere((h) => h == columnName);
        if (index != -1) {
          columnIndices[mapping.key] = index;
        }
      }

      // Processa le righe di dati
      for (int i = 1; i < csvData.length; i++) {
        final row = csvData[i];
        if (row.isEmpty || row.every((cell) => cell.toString().trim().isEmpty)) {
          continue; // Salta righe vuote
        }

        final item = <String, dynamic>{};

        for (var mapping in _columnMapping.entries) {
          final field = mapping.key;
          final columnIndex = columnIndices[field];

          if (columnIndex != null && columnIndex < row.length) {
            final value = row[columnIndex];
            if (value != null) {
              item[field] = value.toString().trim();
            }
          }
        }

        if (item.isNotEmpty) {
          items.add(item);
        }
      }

    } catch (e) {
      throw Exception('Errore parsing CSV: $e\nVerifica il formato del file.');
    }

    return items;
  }

  Future<void> _importaVolumiDalCatalogo() async {
    if (_selectedVolumesForImport.isEmpty) return;

    setState(() {
      _isProcessing = true;
      _status = 'Importazione ${_selectedVolumesForImport.length} volumi dal catalogo...';
    });

    try {
      final databaseService = DatabaseService();
      await databaseService.initialize();

      String csvPath = '';

      if (_selectedVolumesForImport.length == 1) {
        final volume = _selectedVolumesForImport.first;
        final csvPath = await databaseService.exportVolumeToCsv(volume);
        if (csvPath == null) {
          throw Exception('Impossibile esportare il volume');
        }

      } else {
        csvPath = await _esportaVolumiMultipliPerSommario(
            databaseService,
            _selectedVolumesForImport
        );
      }

      final cachedPath = await _salvaCSVInCachePerSommario(csvPath);

      await _importaDaCsvFile(File(cachedPath));

      await _aggiornaListeDaVolumeImportato();

      setState(() {
        _status = '✅ Importati ${_selectedVolumesForImport.length} volumi dal catalogo!';
        _selectedVolumesForImport.clear();
        _volumeSearchController.clear();
      });

    } catch (e, stack) {
      setState(() {
        _status = '❌ Errore importazione: $e';
      });
      debugPrint('Errore importazione volumi: $e\n$stack');
    } finally {
      setState(() => _isProcessing = false);
    }
  }


  Future<void> _importaCSVNelSommario(List<String> csvLines) async {
    if (csvLines.length < 2) return;

    for (int i = 1; i < _braniVolume.length; i++) {
      setState(() {
        _braniVolume[i].numPag = '';
        _braniVolume[i].numOrig = '';
        _braniVolume[i].titolo = '';
        _braniVolume[i].autore = '';
        _braniVolume[i].strumento = '';
        _braniVolume[i].archivio = '';
      });
    }

    int braniImportati = 0;

    for (int i = 1; i < csvLines.length; i++) {
      final line = csvLines[i];
      final values = line.split(',');

      if (values.length >= 3) {
        int targetIndex;
        if (braniImportati < _braniVolume.length - 1) {
          targetIndex = braniImportati + 1;
        } else {
          _aggiungiRiga();
          targetIndex = _braniVolume.length - 1;
        }

        setState(() {
          _braniVolume[targetIndex].numPag = values[0].replaceAll('"', '');
          _braniVolume[targetIndex].numOrig = values.length > 1 ? values[1].replaceAll('"', '') : '';
          _braniVolume[targetIndex].titolo = values.length > 2 ? values[2].replaceAll('"', '') : '';
          _braniVolume[targetIndex].autore = values.length > 3 ? values[3].replaceAll('"', '') : '';
          _braniVolume[targetIndex].strumento = values.length > 4 ? values[4].replaceAll('"', '') : '';
          _braniVolume[targetIndex].archivio = values.length > 5 ? values[5].replaceAll('"', '') : '';

          _paginaControllers[targetIndex].text = _braniVolume[targetIndex].numPag;
          _pagDocControllers[targetIndex].text = _braniVolume[targetIndex].numOrig;
          _titoloControllers[targetIndex].text = _braniVolume[targetIndex].titolo;
        });

        braniImportati++;
      }
    }
  }

  Future<void> _importaVolumeDalCatalogo() async {
    if (_selectedVolumeForImport.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Seleziona prima un volume'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _status = 'Importazione volume "$_selectedVolumeForImport" dal catalogo...';
    });

    try {
      final databaseService = DatabaseService();
      await databaseService.initialize();

      _addConsoleOutput('🔍 Ricerca volume nel catalogo: "$_selectedVolumeForImport"');

      final csvPath = await databaseService.exportVolumeToCsv(_selectedVolumeForImport);

      if (csvPath == null || csvPath.isEmpty) {
        throw Exception('Impossibile esportare il volume: percorso nullo o vuoto');
      }

      _addConsoleOutput('📄 Percorso CSV generato: $csvPath');

      final file = File(csvPath);
      if (!await file.exists()) {
        throw Exception('File CSV non trovato: $csvPath');
      }

      final csvContent = await file.readAsString();
      _addConsoleOutput('📊 Dimensione file: ${csvContent.length} bytes');

      final lines = csvContent.split('\n');
      _addConsoleOutput('📈 Numero righe: ${lines.length}');

      if (lines.length > 0) {
        _addConsoleOutput('📝 Header: ${lines[0]}');
        if (lines.length > 1) {
          _addConsoleOutput('📝 Prima riga dati: ${lines[1]}');
        }
      }

      if (csvContent.trim().isEmpty || lines.length < 2) {
        throw Exception('File CSV vuoto o contiene solo header. Righe: ${lines.length}');
      }

      await _importaCsvRobusto(file);

      await _aggiornaListeDaVolumeImportato();

      setState(() {
        _status = '✅ Volume "$_selectedVolumeForImport" importato!';
        _selectedVolumeForImport = '';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Volume importato con successo'),
          backgroundColor: Colors.green,
        ),
      );

    } catch (e, stack) {
      _addConsoleOutput('❌ Errore importazione volume: $e');
      _addConsoleOutput('🔍 Stack trace: $stack');

      setState(() {
        _status = '❌ Errore: $e';
      });

    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _importaCsvRobusto(File csvFile) async {
    _pulisciListaPrimaImportazione();
    try {
      final csvString = await csvFile.readAsString();

      String cleanCsvString = csvString;
      if (csvString.startsWith('\uFEFF')) {
        cleanCsvString = csvString.substring(1);
        debugPrint('⚠️ Rimosso BOM UTF-8 dal CSV');
      }

      if (cleanCsvString.trim().isEmpty) {
        throw Exception('CSV vuoto dopo pulizia');
      }

      final lines = cleanCsvString.split('\n');
      debugPrint('📊 Righe CSV totali: ${lines.length}');

      if (lines.length < 2) {
        throw Exception('CSV contiene solo header o è vuoto. Righe totali: ${lines.length}');
      }

      final header = lines[0];
      debugPrint('📋 Header CSV: $header');

      final separator = header.contains(';') ? ';' : ',';
      final headerFields = header.split(separator);
      debugPrint('🔍 Separatore rilevato: "$separator"');
      debugPrint('🔍 Campi header: ${headerFields.length}');

      final columnMap = <String, int>{};
      for (int i = 0; i < headerFields.length; i++) {
        final field = headerFields[i].trim().toLowerCase();
        columnMap[field] = i;
        if (i < 5) {
          debugPrint('   [$i] -> "$field"');
        }
      }

      final paginaIndex = _trovaIndiceColonnaCSV(columnMap, ['numpag', 'pagina', 'pag']);
      final titoloIndex = _trovaIndiceColonnaCSV(columnMap, ['titolo', 'titolo brano', 'brano']);
      final autoreIndex = _trovaIndiceColonnaCSV(columnMap, ['autore']);
      final strumentoIndex = _trovaIndiceColonnaCSV(columnMap, ['strumento', 'strumenti']);
      final archivioIndex = _trovaIndiceColonnaCSV(columnMap, ['archivio', 'archivioprovenienza', 'provenienza']);

      debugPrint('🎯 Mappatura colonne CSV:');
      debugPrint('   - Pagina: $paginaIndex');
      debugPrint('   - Titolo: $titoloIndex');
      debugPrint('   - Autore: $autoreIndex');
      debugPrint('   - Strumento: $strumentoIndex');
      debugPrint('   - Archivio: $archivioIndex');

      final nuoviBrani = <BranoVolume>[];

      if (_braniVolume.isNotEmpty) {
        nuoviBrani.add(_braniVolume[0]);
      } else {
        nuoviBrani.add(BranoVolume(
          numero: 1,
          tipoDocu: 'V',
          numPag: '0',
          titolo: _selectedPdf?.path.split('/').last ?? 'Volume Sconosciuto',
        ));
      }

      int righeImportate = 0;
      int righeSaltate = 0;

      setState(() {
        _isProcessing = true;
        _status = 'Importazione CSV in corso... (0/${lines.length - 1} righe)';
      });

      for (int i = 1; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) {
          righeSaltate++;
          continue;
        }

        final values = line.split(separator);

        final pagina = paginaIndex != -1 && paginaIndex < values.length
            ? values[paginaIndex].trim()
            : '';
        final titolo = titoloIndex != -1 && titoloIndex < values.length
            ? values[titoloIndex].trim()
            : '';
        final autore = autoreIndex != -1 && autoreIndex < values.length
            ? values[autoreIndex].trim()
            : '';
        final strumento = strumentoIndex != -1 && strumentoIndex < values.length
            ? values[strumentoIndex].trim()
            : '';
        final archivio = archivioIndex != -1 && archivioIndex < values.length
            ? values[archivioIndex].trim()
            : '';

        if (pagina.isEmpty && titolo.isEmpty) {
          righeSaltate++;
          continue;
        }

        final nuovoBrano = BranoVolume(
          numero: nuoviBrani.length + 1,
          tipoDocu: 'B',
          numPag: pagina,
          numOrig: '',
          titolo: titolo,
          autore: autore,
          strumento: strumento,
          archivio: archivio,
        );

        nuoviBrani.add(nuovoBrano);
        righeImportate++;

        if (righeImportate % 50 == 0) {
          if (mounted) {
            setState(() {
              _status = 'Importazione CSV in corso... ($righeImportate/${lines.length - 1} righe)';
            });
          }
        }

        if (righeImportate <= 5) {
          debugPrint('📥 Importato: "$titolo" (pag. $pagina)');
        }
      }

      debugPrint('✅ Importate $righeImportate righe dal CSV (saltate $righeSaltate righe vuote)');

      if (righeImportate == 0) {
        throw Exception('Nessun dato valido trovato nel CSV');
      }

      if (mounted) {
        setState(() {
          _braniVolume = nuoviBrani;

          _ricreaControllersDaBrani();

          _status = '✅ Importati $righeImportate brani dal CSV';
          _isProcessing = false;
        });
      }

    } catch (e, stack) {
      debugPrint('❌ Errore importazione CSV robusta: $e');
      debugPrint('🔍 Stack trace: $stack');

      if (mounted) {
        setState(() {
          _status = '❌ Errore importazione: $e';
          _isProcessing = false;
        });
      }
      rethrow;
    }
  }

  void _ricreaControllersDaBrani() {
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

    for (int i = 0; i < _braniVolume.length; i++) {
      _paginaControllers.add(TextEditingController(text: _braniVolume[i].numPag));
      _pagDocControllers.add(TextEditingController(text: _braniVolume[i].numOrig));
      _titoloControllers.add(TextEditingController(text: _braniVolume[i].titolo));
      _paginaFocusNodes.add(FocusNode());
      _pagDocFocusNodes.add(FocusNode());
      _titoloFocusNodes.add(FocusNode());
    }
  }

  int _trovaIndiceColonnaCSV(Map<String, int> columnMap, List<String> nomiPossibili) {
    for (final nome in nomiPossibili) {
      final key = nome.toLowerCase();
      if (columnMap.containsKey(key)) {
        return columnMap[key]!;
      }

      for (final existingKey in columnMap.keys) {
        if (existingKey.contains(key)) {
          return columnMap[existingKey]!;
        }
      }
    }
    return -1;
  }

  Future<String> _esportaVolumiMultipliPerSommario(
      DatabaseService dbService,
      List<String> volumes
      ) async {
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'volumi_multipli_sommario_$timestamp.csv';
    final finalPath = '${tempDir.path}/$fileName';

    final sink = File(finalPath).openWrite(encoding: convert.utf8);
    sink.add([0xEF, 0xBB, 0xBF]); // UTF-8 BOM

    bool firstFile = true;
    int totalRecords = 0;

    for (final volume in volumes) {
      final String? tempCsvPath = await dbService.exportVolumeToCsv(volume);

      if (tempCsvPath != null && await File(tempCsvPath).exists()) {
        final file = File(tempCsvPath);
        final lines = await file.readAsLines();

        if (lines.isNotEmpty) {
          if (firstFile) {
            sink.writeln(lines[0]); // Header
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
    debugPrint('📊 Totale record da ${volumes.length} volumi: $totalRecords');

    return finalPath;
  }

  Future<String> _salvaCSVInCachePerSommario(String csvPath) async {
    final dir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory(p.join(dir.path, 'catalogo_cache'));

    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final file = File(csvPath);
    final csvData = await file.readAsString();

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final cachedPath = p.join(cacheDir.path, 'import_sommario_$timestamp.csv');

    await File(cachedPath).writeAsString(csvData);

    await _pulisciCacheSommario(cacheDir);

    return cachedPath;
  }

  Future<void> _caricaVolumiDalCatalogo() async {
    try {
      setState(() {
        _status = 'Caricamento volumi dal catalogo...';
      });

      final databaseService = DatabaseService();
      await databaseService.initialize();

      _volumesFromCatalog = await databaseService.getDistinctVolumes();
      _filteredVolumesForSommario = List.from(_volumesFromCatalog);

      setState(() {
        _status = '✅ ${_volumesFromCatalog.length} volumi caricati';
      });

    } catch (e) {
      setState(() {
        _status = '❌ Errore caricamento volumi: $e';
        _volumesFromCatalog = [];
        _filteredVolumesForSommario = [];
      });
    }
  }

  void _clearSelection() {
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
      _selectedSource = PlaylistSource.manual;
      _selectedPlaylistFile = null;
      _columnMapping.clear();
      _showColumnMapping = false;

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

    final archivioVolume = _braniVolume[0].archivio;

    if (archivioVolume.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Imposta prima la provenienza nel Volume (prima riga)'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      for (var brano in _braniVolume) {
        brano.archivio = archivioVolume;
      }
      _status = 'Provenienza applicata a tutti i ${_braniVolume.length} brani';
    });
  }

  void _aggiungiRiga() {
    setState(() {
      final nuovoBrano = BranoVolume(numero: _braniVolume.length + 1, tipoDocu: 'B', numPag: '', titolo: '');

      if (_braniVolume.isNotEmpty) {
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
    if (index == 0 || _braniVolume.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Il Volume non può essere rimosso'), backgroundColor: Colors.orange, duration: Duration(seconds: 1)),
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

      for (int i = 0; i < _braniVolume.length; i++) {
        _braniVolume[i].numero = i + 1;
      }

      _status = 'Brano rimosso - Totale: ${_braniVolume.length}';
    });
  }

  void _inserisciRigaDopo(int index) {
    setState(() {
      final nuovoBrano = BranoVolume(numero: _braniVolume.length + 1, tipoDocu: 'B', numPag: '', titolo: '');
      _braniVolume.insert(index + 1, nuovoBrano);

      _paginaControllers.insert(index + 1, TextEditingController(text: ''));
      _pagDocControllers.insert(index + 1, TextEditingController(text: ''));
      _titoloControllers.insert(index + 1, TextEditingController(text: ''));
      _paginaFocusNodes.insert(index + 1, FocusNode());
      _pagDocFocusNodes.insert(index + 1, FocusNode());
      _titoloFocusNodes.insert(index + 1, FocusNode());

      for (int i = 0; i < _braniVolume.length; i++) {
        _braniVolume[i].numero = i + 1;
      }

      _status = 'Inserita nuova riga dopo la posizione ${index + 1}';
    });
  }

  Future<void> _extractSummary() async {
    if (_selectedPdf == null) return;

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
          if (mounted) {
            setState(() {
              _status = progress;
            });
          }
        },
      );

      if (result['successo'] == true) {
        final sections = result['sezioni'] as List<Map<String, dynamic>>;
        setState(() {
          _extractedData = sections;
          _status = '✓ Analisi completata! Trovati ${sections.length} brani.';
        });

        _showDetailedReport(result);
      } else {
        setState(() => _status = '❌ ${result['errore']}');
      }
    } catch (e, stack) {
      setState(() => _status = '❌ Errore durante l\'analisi: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _importaDaCsv() async {
    if (_selectedSource == PlaylistSource.file && _selectedPlaylistFile != null) {
      await _loadPlaylistFromFile();
      return;
    }

    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv'], allowMultiple: false);

      if (result != null && result.files.isNotEmpty) {
        final file = File(result.files.first.path!);

        await _importaDaCsvFile(file);

        await _aggiornaListeDaVolumeImportato();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Errore durante l\'importazione: $e'),
            backgroundColor: Colors.red
        ),
      );
    }
  }

  Future<void> _esportaSezioni() async {
    try {
      final braniConDati = _braniVolume.where((brano) =>
      brano.numPag.isNotEmpty || brano.titolo.isNotEmpty).toList();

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

      // Prepara i dati CSV
      final csvData = <List<String>>[];
      csvData.add([
        'numPag',
        'numOrig',
        'TitoloBrano',
        'Autore',
        'Strumento',
        'Archivio',
        'Volume',
        'DataCreazione',
        'tipoDocu'
      ]);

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

      // 👇 CHIEDE PRIMA LA DIRECTORY
      String? selectedDirectory = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Seleziona cartella dove salvare il CSV',
      );

      if (selectedDirectory == null) {
        setState(() {
          _status = 'Esportazione annullata';
        });
        return;
      }

      // Genera nome file
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'brani_volume_$timestamp.csv';

      // Costruisci percorso completo
      final outputPath = '$selectedDirectory/$fileName';

      // Crea il file
      final csvFile = File(outputPath);
      await csvFile.writeAsString(csvString, flush: true);

      setState(() {
        _status = '✅ Esportati ${braniConDati.length} brani in CSV';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('✅ Esportati ${braniConDati.length} brani'),
              Text(
                '📁 $fileName',
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              ),
              Text(
                '📂 ${outputPath.substring(0, outputPath.lastIndexOf('/'))}',
                style: const TextStyle(fontSize: 8),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
        ),
      );

      debugPrint('💾 CSV esportato in: $outputPath');

    } catch (e, stack) {
      debugPrint('❌ Errore esportazione CSV: $e');
      debugPrint('📚 Stack trace: $stack');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _importaDatiAutomatici() {
    if (_extractedData.isEmpty) return;

    int righeImportate = 0;
    for (final item in _extractedData) {
      final indexVuota = _braniVolume.indexWhere((brano) => brano.numPag.isEmpty && brano.titolo.isEmpty);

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
      SnackBar(content: Text('Importati $righeImportate brani nella lista'), backgroundColor: Colors.green, duration: const Duration(seconds: 2)),
    );
  }

  void _importaSingolaSezione(Map<String, dynamic> sezione) {
    final indexVuota = _braniVolume.indexWhere((brano) => brano.numPag.isEmpty && brano.titolo.isEmpty);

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
      SnackBar(content: Text('Importato brano: ${sezione['titolo']}'), backgroundColor: Colors.green, duration: const Duration(seconds: 1)),
    );
  }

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
        const SnackBar(content: Text('Sommario HTML salvato'), backgroundColor: Colors.blue, duration: Duration(seconds: 1)),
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
        content: SingleChildScrollView(child: Text(report, style: const TextStyle(fontFamily: 'monospace', fontSize: 11))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CHIUDI', style: TextStyle(fontSize: 11))),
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

  Widget _buildRigaBranoCompact(int index, bool isMobile, double rowHeight) {
    return Container(
      height: rowHeight,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade300, width: 0.2)),
        color: index.isEven ? Colors.white : Colors.grey.shade50,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // TIPO DOCUMENTO - stessa altezza di tutti gli altri
          SizedBox(
            width: 26,
            height: rowHeight, // Usa rowHeight invece di campoHeight
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _braniVolume[index].tipoDocu == 'V'
                    ? Colors.blue.shade50.withOpacity(0.7)
                    : Colors.green.shade50.withOpacity(0.7),
                borderRadius: BorderRadius.circular(1),
                border: Border.all(
                  color: _braniVolume[index].tipoDocu == 'V'
                      ? Colors.blue.shade300
                      : Colors.green.shade300,
                  width: 0.2,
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

          const SizedBox(width: 1),

          // PAGINA
          SizedBox(
            width: 32,
            height: rowHeight, // Usa rowHeight
            child: TextField(
              controller: _paginaControllers[index],
              focusNode: _paginaFocusNodes[index],
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: Colors.teal,
              ),
              decoration: InputDecoration(
                hintText: 'pag',
                hintStyle: const TextStyle(fontSize: 7),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(1),
                  borderSide: const BorderSide(color: Colors.grey, width: 0.15),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0), // Rimosso vertical padding
                isDense: true,
                isCollapsed: true,
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) => _braniVolume[index].numPag = value,
            ),
          ),

          const SizedBox(width: 1),

          // ORIG
          SizedBox(
            width: 28,
            height: rowHeight, // Usa rowHeight
            child: TextField(
              controller: _pagDocControllers[index],
              focusNode: _pagDocFocusNodes[index],
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 8,
                color: Colors.purple,
              ),
              decoration: InputDecoration(
                hintText: 'orig',
                hintStyle: const TextStyle(fontSize: 6),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(1),
                  borderSide: const BorderSide(color: Colors.grey, width: 0.15),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0), // Rimosso vertical padding
                isDense: true,
                isCollapsed: true,
              ),
              onChanged: (value) => _braniVolume[index].numOrig = value,
            ),
          ),

          const SizedBox(width: 2),

          // TITOLO
          Expanded(
            flex: 3,
            child: SizedBox(
              height: rowHeight, // Usa rowHeight
              child: TextField(
                controller: _titoloControllers[index],
                focusNode: _titoloFocusNodes[index],
                style: const TextStyle(fontSize: 9),
                decoration: InputDecoration(
                  hintText: _braniVolume[index].tipoDocu == 'V' ? 'Volume...' : 'Brano...',
                  hintStyle: const TextStyle(fontSize: 7),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(1),
                    borderSide: const BorderSide(color: Colors.grey, width: 0.15),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0), // Rimosso vertical padding
                  isDense: true,
                  isCollapsed: true,
                ),
                onChanged: (value) => _braniVolume[index].titolo = value,
              ),
            ),
          ),

          const SizedBox(width: 2),

          // AUTORE
          SizedBox(
            width: 95,
            height: rowHeight, // Usa rowHeight
            child: _buildAutoreDropdownCompact(
              value: _braniVolume[index].autore,
              isMobile: isMobile,
              ultraCompact: true,
              onChanged: (value) {
                setState(() {
                  _braniVolume[index].autore = value ?? '';
                });
              },
            ),
          ),

          const SizedBox(width: 2),

          // STRUMENTO
          SizedBox(
            width: 65,
            height: rowHeight, // Usa rowHeight
            child: _buildStrumentoAutocompleteCompact(
              value: _braniVolume[index].strumento,
              isMobile: isMobile,
              ultraCompact: true,
              onChanged: (value) {
                setState(() {
                  _braniVolume[index].strumento = value ?? '';
                });
              },
            ),
          ),

          const SizedBox(width: 2),

          // PROVENIENZA
          SizedBox(
            width: 80,
            height: rowHeight, // Usa rowHeight
            child: _buildDropdownResponsive(
              value: _braniVolume[index].archivio,
              items: _archiviList,
              hintText: 'Archivio...',
              icon: null,
              isMobile: isMobile,
              onChanged: (value) {
                setState(() {
                  _braniVolume[index].archivio = value ?? '';
                });
              },
            ),
          ),

          const SizedBox(width: 2),

          // AZIONI
          SizedBox(
            width: 80,
            height: rowHeight, // Usa rowHeight
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (index > 0)
                  _buildActionButton(
                    icon: Icons.picture_as_pdf,
                    color: _braniVolume[index].numPag.trim().isNotEmpty
                        ? Colors.blue.shade700
                        : Colors.grey.shade400,
                    onPressed: _braniVolume[index].numPag.trim().isNotEmpty
                        ? () => _openInPdf(index)
                        : null,
                    tooltip: 'Vai a pagina PDF',
                  ),

                _buildActionButton(
                  icon: Icons.format_align_left,
                  color: Colors.orange.shade700,
                  onPressed: () => _allineaNumeriPagina(index),
                  tooltip: 'Allinea numeri pagina',
                ),

                _buildActionButton(
                  icon: Icons.delete_outline,
                  color: index == 0 ? Colors.grey.shade400 : Colors.red.shade600,
                  onPressed: index == 0 ? null : () => _rimuoviRiga(index),
                  tooltip: index == 0 ? 'Non cancellabile (Volume)' : 'Cancella riga',
                ),

                _buildActionButton(
                  icon: Icons.add_circle_outline,
                  color: Colors.green.shade600,
                  onPressed: () => _inserisciRigaDopo(index),
                  tooltip: 'Inserisci riga dopo',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

// NUOVA FUNZIONE DI SUPPORTO PER I PULSANTI DI AZIONE
  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
    required String tooltip,
  }) {
    return Container(
      width: 16,
      height: 16,
      alignment: Alignment.center,
      child: IconButton(
        icon: Icon(
          icon,
          size: 9,
          color: color,
        ),
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(
          minWidth: 14,
          minHeight: 14,
          maxWidth: 14,
          maxHeight: 14,
        ),
        tooltip: tooltip,
        splashRadius: 7,
      ),
    );
  }

  Widget _buildEditingStyleList() {
    final isMobile = MediaQuery.of(context).size.width < 768;
    final rowHeight = isMobile ? 18.0 : 20.0;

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
                  color: Colors.grey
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

            Container(
              height: rowHeight,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(2),
              ),
              child: Row(
                children: [
                  SizedBox(width: 26, child: SelectableText('TIPO', style: TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.grey), textAlign: TextAlign.center)),
                  const SizedBox(width: 1),
                  SizedBox(width: 32, child: SelectableText('PAG.', style: TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.grey), textAlign: TextAlign.center)),
                  const SizedBox(width: 1),
                  SizedBox(width: 28, child: SelectableText('ORIG', style: TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.grey), textAlign: TextAlign.center)),
                  const SizedBox(width: 2),
                  Expanded(flex: 3, child: SelectableText('TITOLO', style: TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.grey))),
                  const SizedBox(width: 2),
                  SizedBox(width: 95, child: SelectableText('AUTORE', style: TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.grey))),
                  const SizedBox(width: 2),
                  SizedBox(width: 65, child: SelectableText('STRUMENTO', style: TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.grey))),
                  const SizedBox(width: 2),
                  SizedBox(width: 80, child: SelectableText('PROVENIENZA', style: TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.grey))),
                  const SizedBox(width: 2),
                  SizedBox(width: 80, child: SelectableText('AZIONI', style: TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.grey), textAlign: TextAlign.center)),
                ],
              ),
            ),

            const SizedBox(height: 2),

            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: isMobile ? 350.0 : 450.0,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _braniVolume.length,
                itemBuilder: (context, index) {
                  if (index >= _braniVolume.length ||
                      index >= _paginaControllers.length ||
                      index >= _titoloControllers.length ||
                      index >= _pagDocControllers.length) {
                    return Container(
                      height: rowHeight,
                      color: Colors.red[50],
                      child: Center(
                        child: Text(
                          'Errore: indice $index fuori range',
                          style: const TextStyle(fontSize: 9, color: Colors.red),
                        ),
                      ),
                    );
                  }

                  return _buildRigaBranoCompact(index, isMobile, rowHeight);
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
    bool ultraCompact = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Autocomplete<String>(
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return _autoriList.where((item) => item.isNotEmpty);
            }
            return _autoriList.where((option) =>
                option.toLowerCase().contains(textEditingValue.text.toLowerCase()));
          },
          onSelected: (String selectedValue) {
            onChanged(selectedValue);
          },
          fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
            if (textEditingController.text.isEmpty && value.isNotEmpty) {
              textEditingController.text = value;
            }

            return Container(
              height: double.infinity, // Occupa tutta l'altezza disponibile
              alignment: Alignment.centerLeft,
              child: TextField(
                controller: textEditingController,
                focusNode: focusNode,
                style: TextStyle(
                  fontSize: ultraCompact ? 8 : 9,
                ),
                decoration: InputDecoration(
                  hintText: 'Autore...',
                  hintStyle: TextStyle(fontSize: ultraCompact ? 6 : 7),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 0,
                  ),
                  isDense: true,
                  isCollapsed: true,
                ),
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
                    constraints: BoxConstraints(maxHeight: ultraCompact ? 120 : 150),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (context, i) {
                        final option = options.elementAt(i);
                        return GestureDetector(
                          onTap: () {
                            onSelected(option);
                          },
                          child: Container(
                            height: ultraCompact ? 20 : 22,
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            decoration: BoxDecoration(
                              border: i < options.length - 1
                                  ? Border(bottom: BorderSide(color: Colors.grey.shade200))
                                  : null,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                option,
                                style: TextStyle(
                                  fontSize: ultraCompact ? 7 : 8,
                                  color: Colors.black87,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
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
    bool ultraCompact = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Autocomplete<String>(
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return _strumentiList.where((item) => item.isNotEmpty);
            }
            return _strumentiList.where((option) =>
                option.toLowerCase().contains(textEditingValue.text.toLowerCase()));
          },
          onSelected: (String selectedValue) {
            onChanged(selectedValue);
          },
          fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
            if (textEditingController.text.isEmpty && value.isNotEmpty) {
              textEditingController.text = value;
            }

            return Container(
              height: double.infinity, // Occupa tutta l'altezza disponibile
              alignment: Alignment.centerLeft,
              child: TextField(
                controller: textEditingController,
                focusNode: focusNode,
                style: TextStyle(
                  fontSize: ultraCompact ? 8 : 9,
                ),
                decoration: InputDecoration(
                  hintText: '🎵',
                  hintStyle: TextStyle(
                    fontSize: ultraCompact ? 6 : 7,
                    color: Colors.grey,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 0,
                  ),
                  isDense: true,
                  isCollapsed: true,
                ),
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
                    constraints: BoxConstraints(maxHeight: ultraCompact ? 120 : 150),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (context, i) {
                        final option = options.elementAt(i);
                        return GestureDetector(
                          onTap: () {
                            onSelected(option);
                          },
                          child: Container(
                            height: ultraCompact ? 20 : 22,
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            decoration: BoxDecoration(
                              border: i < options.length - 1
                                  ? Border(bottom: BorderSide(color: Colors.grey.shade200))
                                  : null,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                option,
                                style: TextStyle(
                                  fontSize: ultraCompact ? 7 : 8,
                                  color: Colors.black87,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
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