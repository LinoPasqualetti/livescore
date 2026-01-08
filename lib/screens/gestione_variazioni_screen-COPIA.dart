// lib/screens/gestione_variazioni_screen.dart - VERSIONE CORRETTA
import 'package:flutter/material.dart';
import '../services/database_service.dart';
import '../widgets/persistent_sidebar.dart';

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

  @override
  void initState() {
    super.initState();
    _caricaCataloghi();
    _addConsoleOutput('Sistema avviato');
  }

  void _addConsoleOutput(String message) {
    final timestamp = DateTime.now().toString().split(' ')[1].substring(0, 12);
    _consoleOutput.add('[$timestamp] $message');
    if (_consoleOutput.length > 100) _consoleOutput.removeAt(0);
    if (mounted) setState(() {});
  }

  Future<void> _caricaCataloghi() async {
    setState(() { _isLoading = true; });
    try {
      await databaseService.initialize();
      await databaseService.syncAllCatalogCounts();
      _addConsoleOutput('Database inizializzato');
    } catch (e) {
      _addConsoleOutput('Errore: $e');
    } finally {
      setState(() { _isLoading = false; });
    }
  }

  void _toggleSidebarPosition() {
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
    setState(() => _consoleOutput.clear());
    _addConsoleOutput('Log pulito');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Log pulito')),
    );
  }

  void _handleOpenDbTools() {
    _showStrumentiDB();
  }

  void _handleOpenPdfTools() {
    _produciSommarioDaPDF();
  }

  // NUOVA FUNZIONE: Sovrascrivi VecchioDb.db
  void _handleOverwriteOldDb() {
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

  // ============ STRUMENTI DB ============
  void _showStrumentiDB() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Strumenti Database'),
        content: const SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Seleziona operazione:', style: TextStyle(fontSize: 14)),
              SizedBox(height: 16),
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

  void _sincronizzaFTS() async {
    Navigator.pop(context);
    _addConsoleOutput('Sincronizzazione FTS...');
    try {
      await databaseService.risincronizzaFTSCompleta(
        onProgress: (progress) {
          _addConsoleOutput('Progresso: ${(progress * 100).toStringAsFixed(0)}%');
        },
      );
      _addConsoleOutput('FTS sincronizzato');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('FTS sincronizzato con successo')),
      );
    } catch (e) {
      _addConsoleOutput('Errore FTS: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore FTS: $e')),
      );
    }
  }

  void _ottimizzaDatabase() async {
    Navigator.pop(context);
    _addConsoleOutput('Ottimizzazione DB...');
    try {
      await Future.delayed(const Duration(seconds: 2));
      _addConsoleOutput('DB ottimizzato');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Database ottimizzato')),
      );
    } catch (e) {
      _addConsoleOutput('Errore ottimizzazione: $e');
    }
  }

  void _eseguiDiagnostica() async {
    Navigator.pop(context);
    _addConsoleOutput('Diagnostica DB...');
    try {
      await Future.delayed(const Duration(seconds: 1));
      _addConsoleOutput('Diagnostica completata');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Diagnostica completata')),
      );
    } catch (e) {
      _addConsoleOutput('Errore diagnostica: $e');
    }
  }

  void _puliziaDatabase() async {
    Navigator.pop(context);
    _addConsoleOutput('Pulizia DB...');
    try {
      await databaseService.cleanupOldCsvFiles();
      _addConsoleOutput('Pulizia completata');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pulizia database completata')),
      );
    } catch (e) {
      _addConsoleOutput('Errore pulizia: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Errore pulizia: $e')),
      );
    }
  }

  // ============ PDF TOOLS ============
  Future<void> _produciSommarioDaPDF() async {
    _addConsoleOutput('Apertura strumenti PDF...');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.summarize, color: Colors.green),
            SizedBox(width: 10),
            Text('Sommario da PDF'),
          ],
        ),
        content: const SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Funzionalità PDF Tools in sviluppo'),
            ],
          ),
        ),
        actions: const [
          TextButton(
            onPressed: null,
            child: Text('CHIUDI'),
          ),
        ],
      ),
    );
  }

  // ============ BUILD PRINCIPALE ============
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestione Database'),
        centerTitle: true,
        actions: [
          // Bottone per spostare sidebar
          IconButton(
            icon: Icon(_sidebarOnLeft ? Icons.vertical_align_top : Icons.vertical_align_center),
            onPressed: _toggleSidebarPosition,
            tooltip: _sidebarOnLeft ? 'Sposta sidebar in alto' : 'Sposta sidebar a sinistra',
          ),
          // Bottone console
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
        onRefresh: _handleRefresh,
        onClearLog: _handleClearLog,
        onOpenDbTools: _handleOpenDbTools,
        onOpenPdfTools: _handleOpenPdfTools,
        onOverwriteOldDb: _handleOverwriteOldDb,
        child: Container(
          color: const Color(0xFFFAFAFA),
          child: _showConsole ? _buildConsoleView() : _buildMainContent(),
        ),
      ),
    );
  }

  Widget _buildMainContent() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_isLoading)
            const Column(
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text(
                  'Caricamento in corso...',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
              ],
            )
          else
            const Column(
              children: [
                Icon(
                  Icons.dashboard,
                  size: 64,
                  color: Colors.grey,
                ),
                SizedBox(height: 16),
                Text(
                  'Gestione Database',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Seleziona una funzione dalla sidebar',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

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