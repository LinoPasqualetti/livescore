// lib/screens/gestione_variazioni_screen.dart - VERSIONE CON PDF VIEWER
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/database_service.dart';
import '../widgets/persistent_sidebar.dart';

//import 'widgets/pdf_viewer_widget.dart';
import 'widgets/pdf_viewer_sf_widget.dart'; // Invece di pdf_viewer_widget.dart


class GestioneVariazioniScreen extends StatefulWidget {
  const GestioneVariazioniScreen({super.key});

  @override
  State<GestioneVariazioniScreen> createState() => _GestioneVariazioniScreenState();
}

class _GestioneVariazioniScreenState extends State<GestioneVariazioniScreen> {
  final DatabaseService databaseService = DatabaseService();
  final List<String> _consoleOutput = [];

  bool _isLoading = true;
  bool _showConsole = false;
  bool _sidebarOnLeft = true;
  bool _isMounted = false;

  // VARIABILI PER PDF VIEWER
  String? _selectedPdfPath;
  bool _showPdfViewer = false;
  int _currentPdfPage = 1;
  String? _pdfFileName;

  @override
  void initState() {
    super.initState();
    _isMounted = true;
    _caricaCataloghi();
    _addConsoleOutput('Sistema avviato');
  }

  @override
  void dispose() {
    _isMounted = false;
    super.dispose();
  }

  bool get isSafe => _isMounted && mounted;

  void _addConsoleOutput(String message) {
    if (!isSafe) return;

    final timestamp = DateTime.now().toString().split(' ')[1].substring(0, 12);
    _consoleOutput.add('[$timestamp] $message');
    if (_consoleOutput.length > 100) _consoleOutput.removeAt(0);
    if (isSafe) setState(() {});
  }

  Future<void> _caricaCataloghi() async {
    if (!isSafe) return;

    setState(() { _isLoading = true; });
    try {
      await databaseService.initialize();
      await databaseService.syncAllCatalogCounts();
      _addConsoleOutput('Database inizializzato');
    } catch (e) {
      _addConsoleOutput('Errore: $e');
    } finally {
      if (isSafe) {
        setState(() { _isLoading = false; });
      }
    }
  }

  void _toggleSidebarPosition() {
    if (!isSafe) return;

    setState(() {
      _sidebarOnLeft = !_sidebarOnLeft;
      _addConsoleOutput(
          _sidebarOnLeft ? 'Sidebar spostata a sinistra' : 'Sidebar spostata in alto'
      );
    });
  }

  // ============ FUNZIONI PER LA SIDEBAR ============
  void _handleRefresh() {
    _addConsoleOutput('Refresh dati...');
    _caricaCataloghi();
  }

  void _handleClearLog() {
    if (!isSafe) return;

    setState(() => _consoleOutput.clear());
    _addConsoleOutput('Log pulito');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Log pulito')),
    );
  }

  void _handleOpenDbTools() {
    if (!isSafe) return;
    _showStrumentiDBSicuro();
  }

  // MODIFICA: PDF TOOLS ora apre il selettore PDF
  void _handleOpenPdfTools() {
    if (!isSafe) return;
    _selectAndOpenPdf();
  }

  void _handleOverwriteOldDb() {
    if (!isSafe) return;

    _addConsoleOutput('Avvio procedura sovrascrittura VecchioDb.db...');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sovrascrivi VecchioDb.db'),
        content: const Text('Funzionalità in sviluppo - Sarà implementata per sostituire il database esistente con uno nuovo dal filesystem.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // ============ SELEZIONE E APERTURA PDF ============
  Future<void> _selectAndOpenPdf() async {
    if (!isSafe) return;

    try {
      // CHIUDI IL PDF ATTUALMENTE APERTO
      if (_showPdfViewer && _selectedPdfPath != null) {
        debugPrint('📄 Chiudo PDF precedente: $_selectedPdfPath');
        _closePdfViewer();
        await Future.delayed(const Duration(milliseconds: 300));
      }

      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
        dialogTitle: 'Seleziona un file PDF',
      );

      if (result != null && result.files.isNotEmpty) {
        final filePath = result.files.first.path;
        final fileName = result.files.first.name;

        if (filePath == null) {
          _addConsoleOutput('❌ Errore: percorso file non valido');
          return;
        }

        // Mostra dialog di conferma
        final shouldOpen = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.picture_as_pdf, color: Colors.red),
                SizedBox(width: 10),
                Text('Apri PDF'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fileName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Vuoi aprire questo PDF nel visualizzatore?',
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('ANNULLA'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('APRI PDF'),
              ),
            ],
          ),
        );

        if (shouldOpen == true && isSafe) {
          setState(() {
            _selectedPdfPath = filePath;
            _pdfFileName = fileName;
            _showPdfViewer = true;
            _showConsole = false;
            _currentPdfPage = 1;
          });

          _addConsoleOutput('📄 PDF aperto: $fileName');

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('PDF aperto: $fileName'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        _addConsoleOutput('❌ Nessun file PDF selezionato');
      }
    } catch (e) {
      _addConsoleOutput('❌ Errore selezione PDF: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore selezione PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _truncatePath(String path, int maxLength) {
    if (path.length <= maxLength) return path;
    return '...${path.substring(path.length - maxLength)}';
  }

  void _closePdfViewer() {
    if (!isSafe) return;

    final fileName = _pdfFileName;
    setState(() {
      _showPdfViewer = false;
      _selectedPdfPath = null;
      _pdfFileName = null;
      _currentPdfPage = 1;
    });

    if (fileName != null) {
      _addConsoleOutput('📄 PDF chiuso: $fileName');
    }
  }

  // ============ STRUMENTI DB - VERSIONE SICURA ============
  void _showStrumentiDBSicuro() {
    if (!isSafe) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return AlertDialog(
          title: const Text('🛠️ Strumenti Database'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Seleziona operazione:', style: TextStyle(fontSize: 14)),
                const SizedBox(height: 16),

                // 1. OTTIMIZZA DATABASE
                OutlinedButton(
                  onPressed: () => _eseguiOttimizzazioneDatabaseSicura(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(12),
                    side: const BorderSide(color: Colors.green),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.build, color: Colors.green),
                      SizedBox(width: 12),
                      Expanded(child: Text('Ottimizza Database')),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 2. PULISCI CARTELLA TEMPORANEA
                OutlinedButton(
                  onPressed: () => _pulisciCartellaTempSicura(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(12),
                    side: const BorderSide(color: Colors.orange),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.cleaning_services, color: Colors.orange),
                      SizedBox(width: 12),
                      Expanded(child: Text('Pulisci Cartella Temporanea')),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 3. PULISCI DATABASE - PERICOLOSO
                OutlinedButton(
                  onPressed: () => _pulisciDatabaseSicuro(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(12),
                    side: const BorderSide(color: Colors.red),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.delete_sweep, color: Colors.red),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Pulisci Database (PERICOLOSO)',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 4. Sincronizza FTS
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _sincronizzaFTSSicuro();
                  },
                  child: const Row(
                    children: [
                      Icon(Icons.sync),
                      SizedBox(width: 12),
                      Text('Sincronizza FTS'),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 5. Esegui Diagnostica
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _eseguiDiagnosticaSicura();
                  },
                  child: const Row(
                    children: [
                      Icon(Icons.medical_services),
                      SizedBox(width: 12),
                      Text('Esegui Diagnostica'),
                    ],
                  ),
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
        );
      },
    );
  }

  // ============ METODI DI GESTIONE DATABASE ============

  // ✅ 1. OTTIMIZZAZIONE DATABASE
  Future<void> _eseguiOttimizzazioneDatabaseSicura(BuildContext dialogContext) async {
    if (!isSafe) return;

    final conferma = await showDialog<bool>(
      context: dialogContext,
      builder: (context) => AlertDialog(
        title: const Text('Ottimizzazione Database'),
        content: const Text('Vuoi ottimizzare il database per migliorare le performance?\n\nQuesta operazione può richiedere alcuni secondi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Ottimizza'),
          ),
        ],
      ),
    );

    if (conferma != true || !isSafe) return;

    Navigator.of(dialogContext).pop();
    _addConsoleOutput('Ottimizzazione database in corso...');

    bool progressDialogOpen = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Ottimizzazione in corso...'),
            ],
          ),
        );
      },
    ).then((_) {
      progressDialogOpen = false;
    });

    try {
      final risultato = await databaseService.ottimizzaDatabase();

      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (risultato['success'] == true) {
        _addConsoleOutput('✅ ${risultato['message']}');
        _addConsoleOutput('   Tempo: ${risultato['duration_ms']}ms');

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(risultato['message']),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      } else {
        _addConsoleOutput('❌ Errore: ${risultato['error']}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Errore: ${risultato['error']}'),
            backgroundColor: Colors.red,
          ),
        );
      }

    } catch (e) {
      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('❌ Errore ottimizzazione: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ✅ 2. PULISCI CARTELLA TEMPORANEA
  Future<void> _pulisciCartellaTempSicura(BuildContext dialogContext) async {
    if (!isSafe) return;

    final conferma = await showDialog<bool>(
      context: dialogContext,
      builder: (context) => AlertDialog(
        title: const Text('Pulizia Cartella Temporanea'),
        content: const Text('Vuoi eliminare tutti i file CSV temporanei più vecchi di 24 ore?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Pulisci'),
          ),
        ],
      ),
    );

    if (conferma != true || !isSafe) return;

    Navigator.of(dialogContext).pop();
    _addConsoleOutput('Pulizia cartella temporanea in corso...');

    bool progressDialogOpen = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Pulizia in corso...'),
          ],
        ),
      ),
    ).then((_) {
      progressDialogOpen = false;
    });

    try {
      await databaseService.cleanupTempFiles(
        maxAgeHoursForOthers: 24,
        keepCsvFiles: false,
      );

      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('✅ Cartella temporanea pulita con successo!');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cartella temporanea pulita con successo!'),
          backgroundColor: Colors.green,
        ),
      );

    } catch (e) {
      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('❌ Errore pulizia: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore pulizia: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ✅ 3. PULIZIA DATABASE - PERICOLOSO
  Future<void> _pulisciDatabaseSicuro(BuildContext dialogContext) async {
    if (!isSafe) return;

    final conferma1 = await showDialog<bool>(
      context: dialogContext,
      builder: (context) => AlertDialog(
        title: const Text('⚠️ ATTENZIONE - Pulizia Database'),
        content: const Text(
          'Questa operazione ELIMINERÀ TUTTI i record dal catalogo attivo.\n\n'
              'Questa azione è IRREVERSIBILE!\n\n'
              'Sei assolutamente sicuro di voler continuare?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('ANNULLA'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('PROSEGUI'),
          ),
        ],
      ),
    );

    if (conferma1 != true || !isSafe) return;

    final conferma2 = await showDialog<bool>(
      context: dialogContext,
      builder: (context) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('⛔ CONFERMA FINALE'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Digitare "ELIMINA" per confermare:'),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Digita ELIMINA',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annulla'),
            ),
            ElevatedButton(
              onPressed: () {
                if (controller.text.trim().toUpperCase() == 'ELIMINA') {
                  Navigator.of(context).pop(true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Devi digitare "ELIMINA" per confermare'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('CONFERMA ELIMINAZIONE'),
            ),
          ],
        );
      },
    );

    if (conferma2 != true || !isSafe) return;

    Navigator.of(dialogContext).pop();
    _addConsoleOutput('⚠️ ELIMINAZIONE DATABASE IN CORSO...');

    bool progressDialogOpen = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.red),
            SizedBox(height: 16),
            Text('Eliminazione in corso...', style: TextStyle(color: Colors.red)),
          ],
        ),
      ),
    ).then((_) {
      progressDialogOpen = false;
    });

    try {
      final risultato = await databaseService.pulisciDatabaseCompleto();

      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('🗑️ ${risultato['message']}');
      _addConsoleOutput('   Record eliminati: ${risultato['records_eliminati']}');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(risultato['message']),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );

    } catch (e) {
      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('❌ Errore eliminazione database: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ✅ 4. SINCRONIZZA FTS
  Future<void> _sincronizzaFTSSicuro() async {
    if (!isSafe) return;

    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sincronizza FTS'),
        content: const Text('Vuoi sincronizzare l\'indice di ricerca FTS?\n\nQuesta operazione può richiedere alcuni secondi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            child: const Text('Sincronizza'),
          ),
        ],
      ),
    );

    if (conferma != true || !isSafe) return;

    bool progressDialogOpen = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Sincronizzazione FTS in corso...'),
          ],
        ),
      ),
    ).then((_) {
      progressDialogOpen = false;
    });

    try {
      await databaseService.risincronizzaFTSCompleta(
        onProgress: (progress) {
          if (isSafe) {
            _addConsoleOutput('Progresso FTS: ${(progress * 100).toStringAsFixed(0)}%');
          }
        },
      );

      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('✅ FTS sincronizzato con successo');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('FTS sincronizzato con successo'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('❌ Errore FTS: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore FTS: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ✅ 5. ESEGUI DIAGNOSTICA
  Future<void> _eseguiDiagnosticaSicura() async {
    if (!isSafe) return;

    _addConsoleOutput('Diagnostica DB in corso...');

    bool progressDialogOpen = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Diagnostica in corso...'),
          ],
        ),
      ),
    ).then((_) {
      progressDialogOpen = false;
    });

    try {
      await databaseService.runDiagnostics();

      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('✅ Diagnostica completata');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Diagnostica completata con successo'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (isSafe && progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      _addConsoleOutput('❌ Errore diagnostica: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Errore diagnostica: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ============ BUILD PRINCIPALE ============
  @override
  Widget build(BuildContext context) {
    final bool showPdf = _showPdfViewer && _selectedPdfPath != null;

    return Scaffold(
      appBar: AppBar(
        title: showPdf
            ? Text('PDF Viewer - ${_pdfFileName ?? "Documento"}')
            : const Text('Gestione Cataloghi e Database'),
        centerTitle: true,
        backgroundColor: showPdf ? Colors.red[800] : Colors.blue[800],
        foregroundColor: Colors.white,
        actions: [
          if (showPdf)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _closePdfViewer,
              tooltip: 'Chiudi PDF Viewer',
            )
          else
            IconButton(
              icon: Icon(_sidebarOnLeft ? Icons.vertical_align_top : Icons.vertical_align_center),
              onPressed: _toggleSidebarPosition,
              tooltip: _sidebarOnLeft ? 'Sposta sidebar in alto' : 'Sposta sidebar a sinistra',
            ),
          if (!showPdf)
            IconButton(
              icon: const Icon(Icons.terminal),
              onPressed: () => setState(() => _showConsole = !_showConsole),
              tooltip: _showConsole ? 'Nascondi Log' : 'Mostra Log',
            ),
        ],
      ),
      body: PersistentSidebar(
        position: _sidebarOnLeft ? SidebarPosition.left : SidebarPosition.top,
        sidebarSize: _sidebarOnLeft ? 200 : 60,
// RIMUOVI COMPLETAMENTE QUESTA RIGA ↓
// hideSidebar: showPdf,
        onRefresh: _handleRefresh,
        onClearLog: _handleClearLog,
        onOpenDbTools: _handleOpenDbTools,
        onOpenPdfTools: _handleOpenPdfTools,
        onOverwriteOldDb: _handleOverwriteOldDb,
        child: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/images/FabbricaPerImpostazioni.jpg'),
              fit: BoxFit.cover,
            ),
          ),
          child: _buildMainContent(),
        ),
      ),
    );
  }

  Widget _buildMainContent() {
    if (_showPdfViewer && _selectedPdfPath != null) {
      return _buildPdfViewerScreen();
    } else if (_showConsole) {
      return _buildConsoleView();
    } else {
      return _buildHomeScreen();
    }
  }

  // ============ PDF VIEWER SCREEN ============
  Widget _buildPdfViewerScreen() {
    return Column(
      children: [
        // Header informazioni PDF

        // PDF Viewer Widget
        Expanded(
          child: PdfViewerSfWidget(
            pdfPath: _selectedPdfPath!,
            title: _pdfFileName ?? 'Documento PDF',
            //showControls: true,
// RIMUOVI: showHeader: false,  <-- NON ESISTE
            initialPage: _currentPdfPage,
            backgroundColor: Colors.grey[850],
// RIMUOVI: onPageChanged: (page) { ... },  <-- NON ESISTE
// RIMUOVI: onZoomChanged: (zoom) { ... },  <-- NON ESISTE
          ),
        ),
      ],
    );
  }

  // ============ HOME SCREEN ============
  Widget _buildHomeScreen() {
    return Container(
      color: Colors.black.withOpacity(0.2),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_isLoading)
              Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Container(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      const Text(
                        'Caricamento in corso...',
                        style: TextStyle(fontSize: 16, color: Colors.blue),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                elevation: 12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Container(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.dashboard,
                        size: 72,
                        color: Colors.blue,
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 5,
                            ),
                          ],
                        ),
                        child: const Text(
                          'Gestione Database',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Seleziona una funzione dalla sidebar',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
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

  // ============ CONSOLE VIEW ============
  Widget _buildConsoleView() {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'LOG DEL SISTEMA',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _showConsole = false),
                tooltip: 'Nascondi Log',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Card(
              elevation: 3,
              child: _consoleOutput.isEmpty
                  ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.terminal, size: 48, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'Nessun log disponibile',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              )
                  : ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: _consoleOutput.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                  child: Text(
                    _consoleOutput[index],
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}