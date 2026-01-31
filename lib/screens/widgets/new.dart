import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';
import 'package:livescore/main.dart';
import 'package:livescore/platform/opener_platform_interface.dart';

// Importiamo il nuovo widget
import 'package:livescore/screens/widgets/pdf_viewer_sf_widget.dart';

class FileOpener {
  /// Apre un file (PDF o altro) decidendo se usare il visualizzatore interno o esterno
  static Future<void> openFile({
    required BuildContext context,
    required String percResto,
    required String volume,
    required String tipoMulti,
    int page = 1,
  }) async {
    debugPrint('🚀 FILE OPENER - Analisi percorso per: $volume');

    // 1. Costruzione percorso
    String cleanBase = databaseService.percorsoPdf.trim();
    if (cleanBase.isEmpty) cleanBase = gPercorsoPdf.trim();

    if (cleanBase.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Percorso PDF non configurato.'),
              backgroundColor: Colors.red),
        );
      }
      return;
    }

    // Normalizzazione (Windows/Linux)
    if (Platform.isWindows) {
      cleanBase =
          cleanBase.replaceAll('/', r'\').replaceAll(RegExp(r'\\+$'), '');
      percResto =
          percResto.replaceAll('/', r'\').replaceAll(RegExp(r'^\\+|\\+$'), '');
    } else {
      cleanBase =
          cleanBase.replaceAll(r'\', '/').replaceAll(RegExp(r'/+$'), '');
      percResto =
          percResto.replaceAll(r'\', '/').replaceAll(RegExp(r'^/+|/+$'), '');
    }

    final fullPath = p.join(cleanBase, percResto, volume);

    // 2. Verifica e Apertura
    try {
      final fileType = await FileSystemEntity.type(fullPath);

      if (fileType != FileSystemEntityType.notFound) {
        if (fileType == FileSystemEntityType.directory) {
          await _openDirectory(fullPath);
        } else {
          int effectivePage = (page <= 0) ? 1 : page;

          // 🔥 LOGICA DI APERTURA INTERNA PER PDF
          if (fullPath.toLowerCase().endsWith('.pdf')) {
            if (context.mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      Scaffold(
                        appBar: AppBar(
                          title: Text(volume),
                          backgroundColor: Colors.grey[900],
                        ),
                        body: PdfViewerSfWidget(
                          pdfPath: fullPath,
                          initialPage: effectivePage,
                          title: volume,
                          showHeader: false, // Usiamo l'AppBar dello Scaffold come header
                        ),
                      ),
                ),
              );
            }
          } else {
            // APERTURA ESTERNA (Acrobat/VLC/System) per altri file
            await OpenerPlatformInterface.instance.openPdf(
              context: context,
              filePath: fullPath,
              page: effectivePage,
            );
          }
        }
      } else {
        if (context.mounted) _showErrorSnackBar(context, volume, fullPath);
      }
    } catch (e) {
      debugPrint('❌ Errore apertura: $e');
    }
  }

  static Future<void> _openDirectory(String path) async {
    if (Platform.isWindows) {
      await Process.run('explorer.exe', [path]);
    }
  }

  static void _showErrorSnackBar(BuildContext context, String volume,
      String fullPath) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('File non trovato:\n$volume'),
        backgroundColor: Colors.orange,
        action: SnackBarAction(
          label: 'PERCORSO',
          onPressed: () {
            showDialog(
              context: context,
              builder: (c) =>
                  AlertDialog(
                    title: const Text('Dettaglio Percorso'),
                    content: SelectableText(fullPath),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c),
                          child: const Text('CHIUDI'))
                    ],
                  ),
            );
          },
        ),
      ),
    );
  }

  static String getTipoMultiFromRow(Map<String, dynamic> rowData,
      {String defaultValue = 'PDF'}) {
    final lowerCaseRowData = {
      for (var k in rowData.keys) k.toLowerCase(): rowData[k]
    };
    final tipoMulti = lowerCaseRowData['tipomulti'] as String?;
    if (tipoMulti != null && tipoMulti.isNotEmpty) return tipoMulti;
    return defaultValue;
  }
}