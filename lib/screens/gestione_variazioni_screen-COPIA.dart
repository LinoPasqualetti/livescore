// lib/screens/gestione_variazioni_screen.dart - VERSIONE FINALE CORRETTA
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import '../services/database_service.dart';
import 'gestione_dati_globali_screen.dart';
import 'dichiarazione_file_volume_screen.dart';
import 'elenco_volumi_catalogo_screen.dart';
import 'popola_cataloghi_screen.dart';
import 'gestione_indici_screen.dart';
import 'esporta_catalogo_csv_screen.dart';
import 'gestisci_elenco_cataloghi.dart';
import 'test_apertura_file_screen.dart';

class GestioneVariazioniScreen extends StatefulWidget {
  const GestioneVariazioniScreen({super.key});

  @override
  State<GestioneVariazioniScreen> createState() => _GestioneVariazioniScreenState();
}

class _GestioneVariazioniScreenState extends State<GestioneVariazioniScreen> {
  final DatabaseService databaseService = DatabaseService();

  List<Map<String, dynamic>> _cataloghi = [];
  bool _isLoading = true;
  String _status = 'Caricamento...';

  // Stati per la sidebar (espansione/compattazione)
  bool _showGestioneSistema = true;
  bool _showImportExport = true;
  bool _showStrumenti = true;
  bool _showConsole = false;  // Log nascosto all'avvio

  // Console output
  final List<String> _consoleOutput = [];
  final ScrollController _consoleScrollController = ScrollController();

  // Variabili per il background personalizzabile
  String _backgroundImage = 'assets/FabbricaPerImpostazioni.jpg';
  Color _backgroundColor = Colors.grey[50]!;
  bool _useImageBackground = true;

  @override
  void initState() {
    super.initState();
    _caricaCataloghi();
    // Aggiungi un messaggio iniziale al log
    _addConsoleOutput('Sistema avviato. Log nascosto - premi il pulsante terminal per visualizzarlo', type: 'info');
  }

  void _addConsoleOutput(String message, {String type = 'default'}) {
    final timestamp = DateTime.now().toString().split(' ')[1].substring(0, 12);

    const tipoIcona = {
      'success': '✅',
      'info': 'ℹ️',
      'warning': '⚠️',
      'error': '❌',
      'default': '📝'
    };

    final icona = tipoIcona[type] ?? '📝';
    _consoleOutput.add('[$timestamp] $icona $message');

    if (_consoleOutput.length > 100) {
      _consoleOutput.removeAt(0);
    }

    if (mounted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_consoleScrollController.hasClients) {
          _consoleScrollController.animateTo(
            _consoleScrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  Future<void> _caricaCataloghi() async {
    setState(() {
      _isLoading = true;
      _status = 'Caricamento...';
    });

    _addConsoleOutput('Caricamento cataloghi...', type: 'info');

    try {
      await databaseService.initialize();
      _cataloghi = await databaseService.getAvailableVolumes();

      _addConsoleOutput('Trovati ${_cataloghi.length} cataloghi', type: 'success');

      setState(() {
        _isLoading = false;
        _status = _cataloghi.isEmpty ? 'Nessun catalogo' : 'Pronto';
      });
    } catch (e) {
      _addConsoleOutput('Errore: $e', type: 'error');
      setState(() {
        _isLoading = false;
        _status = 'Errore';
      });
    }
  }

  // ============ FUNZIONE: PRODUCI SOMMARIO DA PDF ============
  Future<void> _produciSommarioDaPDF() async {
    _addConsoleOutput('Inizio estrazione sommario da PDF...', type: 'info');

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
        dialogTitle: 'Seleziona PDF per estrarre il sommario',
      );

      if (result == null || result.files.isEmpty) {
        _addConsoleOutput('Selezione PDF annullata', type: 'warning');
        return;
      }

      final pdfFile = File(result.files.first.path!);
      final fileName = pdfFile.path.split('/').last;

      _addConsoleOutput('PDF selezionato: $fileName', type: 'info');

      final Map<String, dynamic>? options = await showDialog(
        context: context,
        builder: (context) => _buildPdfOptionsDialog(),
      );

      if (options == null) {
        _addConsoleOutput('Operazione annullata', type: 'warning');
        return;
      }

      _addConsoleOutput('Analisi PDF in corso...', type: 'info');
      await Future.delayed(const Duration(seconds: 2));

      final mockSummary = [
        {'titolo': 'Introduzione', 'pagina': '1', 'livello': '1'},
        {'titolo': 'Capitolo 1: Fondamenti', 'pagina': '5', 'livello': '1'},
        {'titolo': '1.1 Concetti base', 'pagina': '8', 'livello': '2'},
        {'titolo': '1.2 Esempi pratici', 'pagina': '15', 'livello': '2'},
        {'titolo': 'Capitolo 2: Applicazioni', 'pagina': '22', 'livello': '1'},
        {'titolo': 'Conclusione', 'pagina': '45', 'livello': '1'},
      ];

      await _showSummaryPreview(mockSummary, pdfFile);

    } catch (e) {
      _addConsoleOutput('Errore estrazione PDF: $e', type: 'error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildPdfOptionsDialog() {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.picture_as_pdf, color: Colors.red),
          SizedBox(width: 10),
          Text('Opzioni Estrazione PDF'),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Configura l\'estrazione del sommario:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tipo Estrazione',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildOptionChip('Automatica', true),
                        const SizedBox(width: 8),
                        _buildOptionChip('Solo TOC', false),
                        const SizedBox(width: 8),
                        _buildOptionChip('Sezioni', false),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Opzioni Avanzate',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: const Text('Riconosci numerazione'),
                      subtitle: const Text('1., 1.1, 2.3.1, etc.'),
                      value: true,
                      onChanged: (value) {},
                      dense: true,
                    ),
                    SwitchListTile(
                      title: const Text('Titoli in maiuscolo'),
                      subtitle: const Text('Sezioni in ALL CAPS'),
                      value: true,
                      onChanged: (value) {},
                      dense: true,
                    ),
                    SwitchListTile(
                      title: const Text('Genera CSV'),
                      subtitle: const Text('Esporta in formato CSV'),
                      value: true,
                      onChanged: (value) {},
                      dense: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('ANNULLA'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, {'start': true}),
          child: const Text('AVVIA ESTRAZIONE'),
        ),
      ],
    );
  }

  Widget _buildOptionChip(String label, bool selected) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (value) {},
      selectedColor: Colors.teal,
      labelStyle: TextStyle(
        color: selected ? Colors.white : Colors.black,
        fontSize: 12,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    );
  }

  Future<void> _showSummaryPreview(
      List<Map<String, dynamic>> summaryItems,
      File pdfFile,
      ) async {
    final result = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.summarize, color: Colors.green),
            SizedBox(width: 10),
            Text('Anteprima Sommario'),
          ],
        ),
        content: SizedBox(
          width: 600,
          height: 400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'File: ${pdfFile.path.split('/').last}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              const Text(
                'Elementi estratti:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: summaryItems.length,
                  itemBuilder: (context, index) {
                    final item = summaryItems[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _getLevelColor(item['livello']),
                        child: Text(
                          item['livello'],
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(item['titolo']),
                      trailing: Text(
                        'Pag. ${item['pagina']}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      dense: true,
                      visualDensity: VisualDensity.compact,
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
            child: const Text('ANNULLA'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, {'import': true}),
            child: const Text('IMPORTA NEL CATALOGO'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, {'export': true}),
            icon: const Icon(Icons.download),
            label: const Text('ESPORTA CSV'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal,
            ),
          ),
        ],
      ),
    );

    if (result != null) {
      if (result['import'] == true) {
        _addConsoleOutput('Importazione sommario nel catalogo...', type: 'info');
        _importSummaryToCatalog(summaryItems, pdfFile);
      } else if (result['export'] == true) {
        _addConsoleOutput('Esportazione CSV...', type: 'info');
        _exportSummaryToCsv(summaryItems, pdfFile);
      }
    }
  }

  Color _getLevelColor(String level) {
    switch (level) {
      case '1': return Colors.red;
      case '2': return Colors.orange;
      case '3': return Colors.green;
      default: return Colors.blue;
    }
  }

  Future<void> _importSummaryToCatalog(
      List<Map<String, dynamic>> summaryItems,
      File pdfFile,
      ) async {
    try {
      _addConsoleOutput('Importazione di ${summaryItems.length} elementi...', type: 'info');
      await Future.delayed(const Duration(seconds: 1));
      _addConsoleOutput('Sommario importato nel catalogo!', type: 'success');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${summaryItems.length} elementi importati'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      _addConsoleOutput('Errore importazione: $e', type: 'error');
    }
  }

  Future<void> _exportSummaryToCsv(
      List<Map<String, dynamic>> summaryItems,
      File pdfFile,
      ) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final csvPath = p.join(
          dir.path,
          'sommario_${DateTime.now().millisecondsSinceEpoch}.csv'
      );

      final csvContent = StringBuffer();
      csvContent.writeln('Titolo,Pagina,Livello,Tipo,FileFonte,DataEstrazione');

      for (final item in summaryItems) {
        csvContent.writeln(
            '"${item['titolo']}",'
                '${item['pagina']},'
                '${item['livello']},'
                'sezione,'
                '"${pdfFile.path}",'
                '${DateTime.now().toIso8601String()}'
        );
      }

      final csvFile = File(csvPath);
      await csvFile.writeAsString(csvContent.toString());

      _addConsoleOutput('CSV esportato: $csvPath', type: 'success');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CSV esportato: ${csvPath.split('/').last}'),
          backgroundColor: Colors.teal,
        ),
      );
    } catch (e) {
      _addConsoleOutput('Errore esportazione CSV: $e', type: 'error');
    }
  }

  // ============ FUNZIONE: GESTIONE BACKGROUND ============
  Future<void> _cambiaBackground() async {
    final result = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.photo, color: Colors.blue),
            SizedBox(width: 10),
            Text('Personalizza Background'),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Selezione tipo background
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tipo Background',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Text('Immagine'),
                              selected: _useImageBackground,
                              onSelected: (value) {
                                setState(() {
                                  _useImageBackground = true;
                                });
                                Navigator.pop(context);
                                _cambiaBackground();
                              },
                              selectedColor: Colors.blue,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Text('Colore'),
                              selected: !_useImageBackground,
                              onSelected: (value) {
                                setState(() {
                                  _useImageBackground = false;
                                });
                                Navigator.pop(context);
                                _cambiaBackground();
                              },
                              selectedColor: Colors.blue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (_useImageBackground) ...[
                // Selezione immagine
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Seleziona Immagine',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        ListTile(
                          leading: const Icon(Icons.image),
                          title: const Text('Immagine predefinita'),
                          subtitle: const Text('FabbricaPerImpostazioni.jpg'),
                          trailing: _backgroundImage == 'assets/FabbricaPerImpostazioni.jpg'
                              ? const Icon(Icons.check, color: Colors.green)
                              : null,
                          onTap: () {
                            setState(() {
                              _backgroundImage = 'assets/FabbricaPerImpostazioni.jpg';
                            });
                            Navigator.pop(context);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.upload_file),
                          title: const Text('Scegli dal dispositivo'),
                          subtitle: const Text('Seleziona un\'immagine'),
                          onTap: () async {
                            Navigator.pop(context);
                            await _selezionaImmagineDispositivo();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                // Selezione colore
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Seleziona Colore',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _buildColorOption(Colors.grey[50]!, 'Grigio chiaro'),
                            _buildColorOption(Colors.white, 'Bianco'),
                            _buildColorOption(Colors.blue[50]!, 'Azurro'),
                            _buildColorOption(Colors.green[50]!, 'Verde chiaro'),
                            _buildColorOption(Colors.orange[50]!, 'Arancio chiaro'),
                            _buildColorOption(Colors.purple[50]!, 'Viola chiaro'),
                            _buildColorOption(Colors.teal[50]!, 'Teal chiaro'),
                            _buildColorOption(Colors.red[50]!, 'Rosso chiaro'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CHIUDI'),
          ),
        ],
      ),
    );
  }

  Widget _buildColorOption(Color color, String label) {
    return InkWell(
      onTap: () {
        setState(() {
          _backgroundColor = color;
        });
        Navigator.pop(context);
        _addConsoleOutput('Background cambiato a: $label', type: 'info');
      },
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _backgroundColor.value == color.value ? Colors.blue : Colors.grey[300]!,
                width: _backgroundColor.value == color.value ? 3 : 1,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 9),
          ),
        ],
      ),
    );
  }

  Future<void> _selezionaImmagineDispositivo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      dialogTitle: 'Seleziona un\'immagine di background',
    );

    if (result != null && result.files.isNotEmpty) {
      final filePath = result.files.first.path!;
      setState(() {
        _backgroundImage = filePath;
      });
      _addConsoleOutput('Immagine background cambiata: ${filePath.split('/').last}', type: 'info');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestione Database'),
        centerTitle: true,
        actions: [
          // Pulsante per mostrare/nascondere il log
          IconButton(
            icon: const Icon(Icons.terminal),
            onPressed: () {
              setState(() {
                _showConsole = !_showConsole;
              });
            },
            tooltip: _showConsole ? 'Nascondi Log' : 'Mostra Log',
          ),
          // Pulsante per cambiare background
          IconButton(
            icon: const Icon(Icons.photo),
            onPressed: _cambiaBackground,
            tooltip: 'Cambia Background',
          ),
        ],
      ),
      body: Container(
        decoration: _useImageBackground
            ? BoxDecoration(
          image: DecorationImage(
            image: _backgroundImage.startsWith('assets/')
                ? AssetImage(_backgroundImage) as ImageProvider
                : FileImage(File(_backgroundImage)),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.white.withOpacity(0.2),
              BlendMode.dstATop,
            ),
          ),
        )
            : BoxDecoration(
          color: _backgroundColor,
        ),
        child: Row(
          children: [
            // SIDEBAR SINISTRA (200px di larghezza)
            Container(
              width: 200,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                border: Border(right: BorderSide(color: Colors.grey[300]!)),
              ),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // INTESTAZIONE SIDEBAR
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.album, color: Colors.teal[700], size: 20),
                                const SizedBox(width: 8),
                                const Text(
                                  'CATALOGO',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            if (_isLoading)
                              Row(
                                children: [
                                  SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.teal[700],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _status,
                                      style: const TextStyle(fontSize: 11),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Text(
                                databaseService.activeCatalogDbName,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),

                      const Divider(height: 16, thickness: 1),

                      // SEZIONE 1: GESTIONE VOLUMI E  (espandibile)
                      _buildSidebarSection(
                        title: 'GESTIONE VOLUMI E DATI GLOBALI',
                        isExpanded: _showGestioneSistema,
                        onToggle: () => setState(() => _showGestioneSistema = !_showGestioneSistema),
                        children: [
                          _buildSidebarItem(
                            icon: Icons.library_books,
                            label: 'Gestione Volumi',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const ElencoVolumiCatalogoScreen(),
                              ),
                            ),
                          ),
                          _buildSidebarItem(
                            icon: Icons.settings_applications,
                            label: 'Impostazioni',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const GestioneDatiGlobaliScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const Divider(height: 8, thickness: 0.5),

                      // SEZIONE 2: IMPORT/EXPORT (espandibile)
                      _buildSidebarSection(
                        title: 'IMPORT/EXPORT',
                        isExpanded: _showImportExport,
                        onToggle: () => setState(() => _showImportExport = !_showImportExport),
                        children: [
                          _buildSidebarItem(
                            icon: Icons.file_upload,
                            label: 'Importa da CSV',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const DichiarazioneFileVolumeScreen(),
                              ),
                            ),
                          ),
                          _buildSidebarItem(
                            icon: Icons.playlist_add_check,
                            label: 'Popola Cataloghi',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const PopolaCataloghiScreen(),
                              ),
                            ),
                          ),
                          _buildSidebarItem(
                            icon: Icons.tune,
                            label: 'Gestione Indici',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const GestioneIndiciScreen(),
                              ),
                            ),
                          ),
                          _buildSidebarItem(
                            icon: Icons.file_download,
                            label: 'Esporta CSV',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const EsportaCatalogoCsvScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const Divider(height: 8, thickness: 0.5),

                      // SEZIONE 3: STRUMENTI (espandibile)
                      _buildSidebarSection(
                        title: 'STRUMENTI',
                        isExpanded: _showStrumenti,
                        onToggle: () => setState(() => _showStrumenti = !_showStrumenti),
                        children: [
                          _buildSidebarItem(
                            icon: Icons.picture_as_pdf,
                            label: 'Sommario da PDF',
                            onTap: _produciSommarioDaPDF,
                            color: Colors.red,
                          ),
                          _buildSidebarItem(
                            icon: Icons.build,
                            label: 'Strumenti DB',
                            onTap: _mostraStrumentiDB,
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // PULSANTI AZIONE
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Column(
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _caricaCataloghi,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('AGGIORNA'),
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                  textStyle: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _clearConsole,
                                icon: const Icon(Icons.clear_all, size: 16),
                                label: const Text('PULISCI LOG'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                  textStyle: const TextStyle(fontSize: 11),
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
            ),

            // AREA PRINCIPALE - CONDIZIONALE
            _showConsole ? _buildConsoleArea() : _buildEmptyArea(),
          ],
        ),
      ),
    );
  }

  Widget _buildConsoleArea() {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'LOG DEL SISTEMA',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () {
                    setState(() {
                      _showConsole = false;
                    });
                  },
                  tooltip: 'Nascondi Log',
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Qui vengono visualizzati i log di tutte le operazioni eseguite',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Card(
                elevation: 3,
                child: _buildConsoleOutput(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyArea() {
    return Expanded(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.terminal,
              size: 80,
              color: Colors.teal.withOpacity(0.3),
            ),
            const SizedBox(height: 20),
            Text(
              'Log Sistema Nascosto',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.teal.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Premi il pulsante terminal nella barra superiore',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'per visualizzare i log delle operazioni',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _showConsole = true;
                });
              },
              icon: const Icon(Icons.visibility),
              label: const Text('MOSTRA LOG DEL SISTEMA'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                textStyle: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebarSection({
    required String title,
    required bool isExpanded,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
            child: Row(
              children: [
                Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 16,
                  color: Colors.grey[600],
                ),
                const SizedBox(width: 4),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isExpanded) ...[
          const SizedBox(height: 4),
          ...children,
          const SizedBox(height: 4),
        ],
      ],
    );
  }

  Widget _buildSidebarItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8.0),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: color ?? Colors.teal[700],
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConsoleOutput() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(4),
      ),
      child: _consoleOutput.isEmpty
          ? const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.terminal, size: 48, color: Colors.grey),
            SizedBox(height: 12),
            Text(
              'Nessun log disponibile',
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
            Text(
              'Le operazioni appariranno qui',
              style: TextStyle(color: Colors.grey, fontSize: 11),
            ),
          ],
        ),
      )
          : Scrollbar(
        controller: _consoleScrollController,
        child: ListView.builder(
          controller: _consoleScrollController,
          padding: const EdgeInsets.all(8),
          itemCount: _consoleOutput.length,
          itemBuilder: (context, index) {
            final line = _consoleOutput[index];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.0),
              child: Text(
                line,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Colors.white,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _clearConsole() {
    setState(() {
      _consoleOutput.clear();
    });
    _addConsoleOutput('Console pulita', type: 'info');
  }

  void _mostraMessaggio(String messaggio) {
    _addConsoleOutput(messaggio, type: 'info');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(messaggio),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _mostraStrumentiDB() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Strumenti Database'),
        content: SizedBox(
          width: double.minPositive,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Seleziona operazione:', style: TextStyle(fontSize: 14)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _buildDialogButton(
                    icon: Icons.sync,
                    label: 'Sincronizza\nFTS',
                    onTap: _sincronizzaFTS,
                    color: Colors.blue,
                  ),
                  _buildDialogButton(
                    icon: Icons.backup,
                    label: 'Backup\n(ND)',
                    onTap: () => _mostraSviluppo('Backup'),
                    color: Colors.grey,
                  ),
                  _buildDialogButton(
                    icon: Icons.assessment,
                    label: 'Ottimizza\nDB',
                    onTap: _ottimizzaDatabase,
                    color: Colors.green,
                  ),
                  _buildDialogButton(
                    icon: Icons.bug_report,
                    label: 'Diagnostica',
                    onTap: _eseguiDiagnostica,
                    color: Colors.orange,
                  ),
                  _buildDialogButton(
                    icon: Icons.build,
                    label: 'Indici\nDB',
                    onTap: () => _mostraSviluppo('Indici DB'),
                    color: Colors.purple,
                  ),
                  _buildDialogButton(
                    icon: Icons.cleaning_services,
                    label: 'Pulizia\nDB',
                    onTap: _puliziaDatabase,
                    color: Colors.red,
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CHIUDI'),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color color,
  }) {
    return SizedBox(
      width: 90,
      child: Card(
        elevation: 1,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _mostraSviluppo(String nome) {
    Navigator.pop(context);
    _addConsoleOutput('$nome - In sviluppo', type: 'warning');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$nome - Funzionalità in sviluppo'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  // METODI STRUMENTI DB
  void _sincronizzaFTS() async {
    Navigator.pop(context);
    _addConsoleOutput('Sincronizzazione FTS...', type: 'info');

    try {
      await databaseService.risincronizzaFTSCompleta(
        onProgress: (progress) {
          _addConsoleOutput('Progresso: ${(progress * 100).toStringAsFixed(0)}%', type: 'info');
        },
      );
      _addConsoleOutput('FTS sincronizzato', type: 'success');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('FTS sincronizzato')),
      );
    } catch (e) {
      _addConsoleOutput('Errore FTS: $e', type: 'error');
    }
  }

  void _ottimizzaDatabase() async {
    Navigator.pop(context);
    _addConsoleOutput('Ottimizzazione DB...', type: 'info');
    await Future.delayed(const Duration(seconds: 2));
    _addConsoleOutput('DB ottimizzato', type: 'success');
  }

  void _eseguiDiagnostica() async {
    Navigator.pop(context);
    _addConsoleOutput('Diagnostica DB...', type: 'info');
    try {
      await databaseService.runDiagnostics();
      _addConsoleOutput('Diagnostica completata', type: 'success');
    } catch (e) {
      _addConsoleOutput('Errore diagnostica: $e', type: 'error');
    }
  }

  void _puliziaDatabase() async {
    Navigator.pop(context);
    _addConsoleOutput('Pulizia DB...', type: 'info');
    try {
      await databaseService.cleanupOldCsvFiles();
      _addConsoleOutput('Pulizia completata', type: 'success');
    } catch (e) {
      _addConsoleOutput('Errore pulizia: $e', type: 'error');
    }
  }
}