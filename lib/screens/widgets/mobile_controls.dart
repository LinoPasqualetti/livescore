import 'package:flutter/material.dart';
import 'dart:io';

class MobileControls extends StatelessWidget {
  final File selectedPdf;
  final bool isProcessing;
  final String status;
  final VoidCallback onSelectPdf;
  final VoidCallback onExportCsv;
  final VoidCallback onClearSelection;
  final VoidCallback onExtractSummary;
  final VoidCallback onApplicaCampiVolumeATutti;
  final VoidCallback onAggiungiRiga;
  final VoidCallback onImportaDaCsv;
  final VoidCallback onEsportaSezioni;
  final String csvMode;
  final Function(String?) onCsvModeChanged;
  final String autoreVolume;
  final List<String> autoriList;
  final Function(String?) onAutoreChanged;
  final String strumentoVolume;
  final List<String> strumentiList;
  final Function(String?) onStrumentoChanged;
  final String archivioVolume;
  final List<String> archiviList;
  final Function(String?) onArchivioChanged;
  final List<BranoVolume> braniVolume;
  final List<TextEditingController> paginaControllers;
  final List<TextEditingController> pagDocControllers;
  final List<TextEditingController> titoloControllers;
  final List<FocusNode> paginaFocusNodes;
  final List<FocusNode> pagDocFocusNodes;
  final List<FocusNode> titoloFocusNodes;
  final Function(int) onOpenInPdf;
  final Function(int) onRimuoviRiga;
  final List<Map<String, dynamic>> extractedData;
  final VoidCallback onImportaDatiAutomatici;
  final Function(Map<String, dynamic>) onImportaSingolaSezione;

  const MobileControls({
    super.key,
    required this.selectedPdf,
    required this.isProcessing,
    required this.status,
    required this.onSelectPdf,
    required this.onExportCsv,
    required this.onClearSelection,
    required this.onExtractSummary,
    required this.onApplicaCampiVolumeATutti,
    required this.onAggiungiRiga,
    required this.onImportaDaCsv,
    required this.onEsportaSezioni,
    required this.csvMode,
    required this.onCsvModeChanged,
    required this.autoreVolume,
    required this.autoriList,
    required this.onAutoreChanged,
    required this.strumentoVolume,
    required this.strumentiList,
    required this.onStrumentoChanged,
    required this.archivioVolume,
    required this.archiviList,
    required this.onArchivioChanged,
    required this.braniVolume,
    required this.paginaControllers,
    required this.pagDocControllers,
    required this.titoloControllers,
    required this.paginaFocusNodes,
    required this.pagDocFocusNodes,
    required this.titoloFocusNodes,
    required this.onOpenInPdf,
    required this.onRimuoviRiga,
    required this.extractedData,
    required this.onImportaDatiAutomatici,
    required this.onImportaSingolaSezione,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Column(
          children: [
            _buildFileActionsRowMobile(),
            const SizedBox(height: 4),
            _buildFileInfoCardMobile(),
            const SizedBox(height: 4),
            _buildCampiVolumeEAnalisiMobile(),
            const SizedBox(height: 4),
            _buildCsvTypeCardMobile(),
            const SizedBox(height: 4),
            _buildStatusEBraniActionsMobile(),
            const SizedBox(height: 4),
            _buildBraniListCardMobile(),
            const SizedBox(height: 4),
            if (extractedData.isNotEmpty) _buildRisultatiCardMobile(),
          ],
        ),
      ),
    );
  }

  // Copia qui i metodi _build*Mobile dal tuo codice originale
  // Ad esempio:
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
                onPressed: isProcessing ? null : onSelectPdf,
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
                onPressed: isProcessing ? null : onExportCsv,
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
                onPressed: isProcessing ? null : onClearSelection,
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

// ... copia tutti gli altri metodi _build*Mobile dal codice originale
// Widget _buildFileInfoCardMobile() { ... }
// Widget _buildCampiVolumeEAnalisiMobile() { ... }
// ecc.
}

// Aggiungi questa classe nello stesso file o in un file separato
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