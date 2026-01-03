// lib/screens/produci_sommario_pdf_screen.dart - VERSIONE CORRETTA
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import '../services/pdf_real_extractor_windows.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sommario da PDF'),
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        children: [
          // Intestazione
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  const Icon(Icons.picture_as_pdf, size: 48, color: Colors.red),
                  const SizedBox(height: 8),
                  const Text(
                    'ESTRAI SOMMARIO DA PDF',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Carica un file PDF per generare un sommario',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Selezione file
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  ElevatedButton.icon(
                    onPressed: _isProcessing ? null : _selectPdfFile,
                    icon: const Icon(Icons.attach_file),
                    label: const Text('SELEZIONA PDF'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),

                  if (_selectedPdf != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.green),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedPdf!.path.split('/').last,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${(_selectedPdf!.lengthSync() / 1024).toStringAsFixed(1)} KB',
                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Stato
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  if (_isProcessing)
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  else
                    Icon(
                      Icons.info,
                      color: _status.contains('Errore') ? Colors.red : Colors.blue,
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _status,
                      style: TextStyle(
                        color: _status.contains('Errore') ? Colors.red : Colors.grey[700],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottoni azione
          if (_selectedPdf != null && !_isProcessing) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _extractSummary,
                    icon: const Icon(Icons.search),
                    label: const Text('ANALIZZA'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _clearSelection,
                    icon: const Icon(Icons.clear),
                    label: const Text('CANCELLA'),
                  ),
                ),
              ],
            ),
          ],

          // Risultati
          if (_extractedData.isNotEmpty) ...[
            const SizedBox(height: 12),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('RISULTATI', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          itemCount: _extractedData.length,
                          itemBuilder: (context, index) {
                            final item = _extractedData[index];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: _getLevelColor(item['livello']),
                                child: Text(item['livello'].toString(), style: const TextStyle(fontSize: 10, color: Colors.white)),
                              ),
                              title: Text(item['titolo']),
                              subtitle: Text('Pagina ${item['pagina']}'),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            ElevatedButton.icon(
              onPressed: _exportToCsv,
              icon: const Icon(Icons.file_download),
              label: const Text('ESPORTA CSV'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
              ),
            ),
          ] else ...[
            const Expanded(child: SizedBox()),
          ],

          // Info
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Row(
              children: [
                Icon(Icons.info, size: 16, color: Colors.blue),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Carica un file PDF per generare un sommario di base',
                    style: TextStyle(fontSize: 11, color: Colors.blue),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
        });
      }
    } catch (e) {
      setState(() => _status = 'Errore: $e');
    }
  }

  // ============ METODO PRINCIPALE DI ANALISI ============
  Future<void> _extractSummary() async {
    if (_selectedPdf == null) return;

    setState(() {
      _isProcessing = true;
      _status = 'Analisi approfondita in corso...';
      _extractedData.clear();
    });

    try {
      final extractor = PdfRealExtractorWindows();
      final analysisResult = await extractor.analyzeAndExport(_selectedPdf!);

      if (analysisResult['successo'] == true) {
        final sections = analysisResult['sezioni'] as List<Map<String, dynamic>>;

        setState(() {
          _extractedData = sections;
          _status = '✅ Trovate ${sections.length} sezioni su ${analysisResult['pagine_coperte']} pagine';
        });

        _showDetailedReport(analysisResult);

        final htmlContent = extractor.generateHtmlOutline(sections);
        await _saveHtmlPreview(htmlContent);

      } else {
        setState(() {
          _status = '⚠️ ${analysisResult['errore']}';
        });
      }

    } catch (e) {
      setState(() {
        _status = '❌ Errore: $e';
      });
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  // ============ METODO PER SALVARE HTML ============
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
          duration: Duration(seconds: 2),
        ),
      );

    } catch (e) {
      debugPrint('❌ Errore salvataggio HTML: $e');
    }
  }

  // ============ METODO PER ESPORTARE REPORT ============
  Future<void> _exportFullReport(Map<String, dynamic> analysisResult) async {
    setState(() => _isProcessing = true);

    try {
      final dir = await getApplicationDocumentsDirectory();
      final reportPath = p.join(dir.path, 'report_analisi_${DateTime.now().millisecondsSinceEpoch}.txt');

      final sections = analysisResult['sezioni'] as List<Map<String, dynamic>>;
      final metadata = analysisResult['metadata'] as Map<String, dynamic>;

      final report = StringBuffer();

      report.writeln('============================================================');
      report.writeln('REPORT ANALISI PDF');
      report.writeln('============================================================');
      report.writeln();
      report.writeln('📄 FILE ANALIZZATO: ${metadata['nome']}');
      report.writeln('📏 DIMENSIONE: ${metadata['dimensione_kb']} KB (${metadata['dimensione_mb']} MB)');
      report.writeln('📅 DATA ANALISI: ${analysisResult['data_analisi']}');
      report.writeln('⏱️ TEMPO ELABORAZIONE: ${analysisResult['tempo_elaborazione']}');
      report.writeln();
      report.writeln('📊 STATISTICHE:');
      report.writeln('  • Sezioni trovate: ${sections.length}');
      report.writeln('  • Livelli distinti: ${analysisResult['livelli_distinti']}');
      report.writeln('  • Pagine coperte: ${analysisResult['pagine_coperte']}');
      report.writeln();
      report.writeln('============================================================');
      report.writeln('📋 SOMMARIO COMPLETO');
      report.writeln('============================================================');
      report.writeln();

      for (final section in sections) {
        final indent = '  ' * (section['livello'] as int);
        report.writeln('$indent• ${section['titolo']}');
        report.writeln('${indent}  Pagina: ${section['pagina']} | Tipo: ${section['tipo']} | Fonte: ${section['fonte']}');
        report.writeln();
      }

      report.writeln('============================================================');
      report.writeln('🔧 METADATI TECNICI');
      report.writeln('============================================================');
      report.writeln();

      for (final entry in metadata.entries) {
        report.writeln('  ${entry.key}: ${entry.value}');
      }

      final reportFile = File(reportPath);
      await reportFile.writeAsString(report.toString());

      setState(() {
        _status = '📋 Report esportato';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Report esportato: ${reportPath.split('/').last}'),
          backgroundColor: Colors.green,
        ),
      );

    } catch (e) {
      setState(() {
        _status = '❌ Errore export report: $e';
      });
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // ============ METODO PER MOSTRARE REPORT ============
  void _showDetailedReport(Map<String, dynamic> analysisResult) {
    final sections = analysisResult['sezioni'] as List<Map<String, dynamic>>;
    final metadata = analysisResult['metadata'] as Map<String, dynamic>;

    String report = '📊 REPORT ANALISI PDF\n\n';
    report += '📄 File: ${metadata['nome']}\n';
    report += '📏 Dimensioni: ${metadata['dimensione_kb']} KB\n';
    report += '📈 Sezioni trovate: ${sections.length}\n';
    report += '📖 Pagine coperte: ${analysisResult['pagine_coperte']}\n';
    report += '⏱️ Tempo elaborazione: ${analysisResult['tempo_elaborazione']}\n\n';

    report += '📋 SOMMARIO ESTRATTO:\n';

    for (int i = 0; i < sections.length && i < 10; i++) {
      final section = sections[i];
      final indent = '  ' * (section['livello'] as int);
      report += '$indent• ${section['titolo']} (Pag. ${section['pagina']})\n';
    }

    if (sections.length > 10) {
      report += '  ... e altre ${sections.length - 10} sezioni\n';
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📊 Report Analisi'),
        content: SingleChildScrollView(
          child: Text(report, style: const TextStyle(fontFamily: 'monospace')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CHIUDI'),
          ),
          OutlinedButton(
            onPressed: () {
              Navigator.pop(context);
              _exportFullReport(analysisResult);
            },
            child: const Text('ESPORTA REPORT'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _exportToCsv();
            },
            child: const Text('ESPORTA CSV'),
          ),
        ],
      ),
    );
  }

  // ============ METODO PER ESPORTARE CSV ============
  Future<void> _exportToCsv() async {
    if (_extractedData.isEmpty || _selectedPdf == null) return;

    setState(() => _isProcessing = true);

    try {
      final dir = await getApplicationDocumentsDirectory();
      final csvPath = p.join(dir.path, 'sommario_${DateTime.now().millisecondsSinceEpoch}.csv');

      final csvData = [['Titolo', 'Pagina', 'Livello', 'Tipo', 'File Fonte', 'Data']];

      for (final item in _extractedData) {
        csvData.add([
          item['titolo']?.toString() ?? '',
          item['pagina']?.toString() ?? '',
          item['livello']?.toString() ?? '',
          item['tipo']?.toString() ?? '',
          item['file_fonte']?.toString() ?? '',
          DateTime.now().toIso8601String(),
        ]);
      }

      final csvString = const ListToCsvConverter().convert(csvData);
      _generatedCsv = File(csvPath);
      await _generatedCsv!.writeAsString(csvString);

      setState(() => _status = 'CSV esportato');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('CSV esportato con successo'), backgroundColor: Colors.green),
      );

    } catch (e) {
      setState(() => _status = 'Errore esportazione: $e');
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // ============ METODO PER CANCELLARE SELEZIONE ============
  void _clearSelection() {
    setState(() {
      _selectedPdf = null;
      _extractedData.clear();
      _status = 'Pronto';
    });
  }
}