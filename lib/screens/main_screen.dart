// lib/screens/main_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:livescore/screens/csv_viewer_screen.dart';
import 'package:livescore/screens/funzioni_variazione_dati_screen.dart';
import 'package:livescore/screens/gestione_variazioni_screen.dart';
import 'package:livescore/services/database_service.dart';
import 'package:livescore/main.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  _MainScreenState createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  Map<String, dynamic> _currentVolume = {};

  @override
  void initState() {
    super.initState();
    _loadCurrentVolume();
    databaseService.addListener(_loadCurrentVolume);
  }

  @override
  void dispose() {
    databaseService.removeListener(_loadCurrentVolume);
    super.dispose();
  }

  Future<void> _loadCurrentVolume() async {
    try {
      final volume = await databaseService.getCurrentVolume();
      if (mounted) {
        setState(() {
          _currentVolume = volume;
        });
      }
    } catch (e) {
      debugPrint('Errore caricamento volume corrente: $e');
    }
  }

  void _navigateTo(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  Widget _buildCurrentScreen() {
    switch (_selectedIndex) {
      case 0:
        return HomePage(
          currentVolume: _currentVolume,
          navigateTo: _navigateTo,
        );
      case 1:
        return const CsvViewerScreen();
      case 2:
        return const FunzioniVariazioneDatiScreen();
      case 3:
        return const GestioneVariazioniScreen();
      default:
        return HomePage(
          currentVolume: _currentVolume,
          navigateTo: _navigateTo,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildCurrentScreen(),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: Colors.indigo[800],
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Ricerca CSV'),
          BottomNavigationBarItem(icon: Icon(Icons.storage_outlined), label: 'Ricerca DB'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Gestione'),
        ],
        currentIndex: _selectedIndex,
        onTap: _navigateTo,
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  final Map<String, dynamic> currentVolume;
  final Function(int) navigateTo;

  const HomePage({
    super.key,
    required this.currentVolume,
    required this.navigateTo,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _isReindexing = false;
  double _reindexProgress = 0.0;
  String _appVersion = '';
  String _displayDate = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadVersionInfo();
  }

  Future<void> _loadVersionInfo() async {
    String version = '';
    String displayDate = '';

    try {
      // LEGGE LA VERSIONE DIRETTAMENTE DA pubspec.yaml
      final String pubspecYaml = await rootBundle.loadString('pubspec.yaml');
      final List<String> lines = pubspecYaml.split('\n');

      for (String line in lines) {
        if (line.trim().startsWith('version:')) {
          final versionFull = line.replaceAll('version:', '').trim();
          final parts = versionFull.split('+');
          version = parts[0];  // es. "1.0.1"
          final buildNumber = parts.length > 1 ? parts[1] : '';

          if (buildNumber.isNotEmpty) {
            displayDate = _formatDateFromBuildNumber(buildNumber);
          } else {
            displayDate = _formatDate(DateTime.now());
          }
          break;
        }
      }

      if (version.isEmpty) {
        version = '1.0.0';
        displayDate = _formatDate(DateTime.now());
      }

      if (mounted) {
        setState(() {
          _appVersion = version;
          _displayDate = displayDate;
          _isLoading = false;
        });
      }

      debugPrint('Versione letta: $version, Data: $displayDate');

    } catch (e) {
      debugPrint('Errore caricamento versione: $e');
      if (mounted) {
        setState(() {
          _appVersion = '1.0.0';
          _displayDate = _formatDate(DateTime.now());
          _isLoading = false;
        });
      }
    }
  }

  // Converte build number (es. 202606061236) in data "6 Giugno 2026"
  String _formatDateFromBuildNumber(String buildNumber) {
    if (buildNumber.length >= 8) {
      final year = buildNumber.substring(0, 4);
      final month = buildNumber.substring(4, 6);
      final day = buildNumber.substring(6, 8);

      final yearInt = int.tryParse(year);
      final monthInt = int.tryParse(month);
      final dayInt = int.tryParse(day);

      if (yearInt != null && monthInt != null && dayInt != null &&
          monthInt >= 1 && monthInt <= 12 && dayInt >= 1 && dayInt <= 31) {
        final date = DateTime(yearInt, monthInt, dayInt);
        return _formatDate(date);
      }
    }
    return _formatDate(DateTime.now());
  }

  // Formatta una data in "6 Giugno 2026"
  String _formatDate(DateTime date) {
    final monthNames = [
      'Gennaio', 'Febbraio', 'Marzo', 'Aprile', 'Maggio', 'Giugno',
      'Luglio', 'Agosto', 'Settembre', 'Ottobre', 'Novembre', 'Dicembre'
    ];
    return '${date.day} ${monthNames[date.month - 1]} ${date.year}';
  }

  Future<void> _reindexFTS() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [Icon(Icons.search_off, color: Colors.orange), SizedBox(width: 8), Text('Reindicizzazione FTS')],
        ),
        content: const Text('Vuoi ricostruire completamente l\'indice di ricerca per il catalogo attivo?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ANNULLA')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
            child: const Text('REINDICIZZA'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isReindexing = true;
      _reindexProgress = 0.0;
    });

    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return StatefulBuilder(
              builder: (context, setModalState) {
                return AlertDialog(
                  title: const Text('Reindicizzazione in corso...'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Attendi il completamento dell\'operazione.', style: TextStyle(fontSize: 13)),
                      const SizedBox(height: 20),
                      LinearProgressIndicator(
                        value: _reindexProgress,
                        backgroundColor: Colors.grey.shade200,
                        color: Colors.orange,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${(_reindexProgress * 100).toInt()}%',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                      ),
                    ],
                  ),
                );
              }
          );
        }
    );

    try {
      await databaseService.risincronizzaFTSCompleta(
          onProgress: (progress) {
            if (mounted) {
              setState(() {
                _reindexProgress = progress;
              });
            }
          }
      );

      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Reindicizzazione completata con successo!'), backgroundColor: Colors.green)
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Errore: $e'), backgroundColor: Colors.red)
        );
      }
    } finally {
      if (mounted) setState(() => _isReindexing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String nomeCatalogo = widget.currentVolume['nome_catalogo']?.toString() ?? 'Nessun Catalogo';
    final String brani = widget.currentVolume['conteggio_brani']?.toString() ?? '0';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Score', style: TextStyle(color: Colors.yellowAccent, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.blueGrey[700],
        actions: [
          IconButton(
            icon: _isReindexing
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.yellowAccent))
                : const Icon(Icons.refresh, color: Colors.yellowAccent),
            onPressed: _isReindexing ? null : _reindexFTS,
            tooltip: 'Reindicizza FTS',
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16.0, left: 8.0),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(nomeCatalogo, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                  Text('Brani: $brani', style: const TextStyle(fontSize: 9, color: Colors.yellowAccent)),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Image.asset('assets/images/JazzSessionCubistaOrizzontale.jpg', fit: BoxFit.cover),
            //child: Image.asset('assets/images/SfondoLibriRBeAebCubista.jpg', fit: BoxFit.cover),
          ),
          Container(color: Colors.black.withOpacity(0.4)),
          Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (_isLoading)
                    const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  else
                    Text(
                      'Benvenuto! Versione $_appVersion - Distribuzione del $_displayDate',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  const SizedBox(height: 40),
                  _buildMenuButton(context, 'Ricerca Database', Icons.storage_outlined, 2, Colors.indigo, Colors.white),
                  const SizedBox(height: 16),
                  _buildMenuButton(context, 'Gestione e Dati', Icons.edit_document, 3, Colors.teal, Colors.white),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuButton(BuildContext context, String label, IconData icon, int index, Color bgColor, Color textColor) {
    return SizedBox(
      width: 280,
      child: ElevatedButton.icon(
        icon: Icon(icon, size: 20),
        label: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(label, style: const TextStyle(fontSize: 16))),
        style: ElevatedButton.styleFrom(backgroundColor: bgColor, foregroundColor: textColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        onPressed: () => widget.navigateTo(index),
      ),
    );
  }
}