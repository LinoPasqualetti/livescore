// lib/utils/file_opener.dart - VERSIONE CORRETTA CON DISTINZIONE PIATTAFORMA

import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';
import 'package:livescore/main.dart';
import 'package:livescore/platform/opener_platform_interface.dart';
import 'package:livescore/screens/widgets/pdf_viewer_sf_widget.dart';
import 'dart:io' show Platform; // 🔴 IMPORT PER DETECTARE PIATTAFORMA

class FileOpener {
  static Future<void> openFile({
    required BuildContext context,
    required String percResto,
    required String volume,
    required String tipoMulti,
    int page = 1,
  }) async {
    String cleanBase = databaseService.percorsoPdf.trim();
    if (cleanBase.isEmpty) cleanBase = gPercorsoPdf.trim();

    if (cleanBase.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Percorso PDF non configurato.')));
      }
      return;
    }

    // Normalizzazione percorsi
    if (Platform.isWindows) {
      cleanBase = cleanBase.replaceAll('/', r'\').replaceAll(RegExp(r'\\+$'), '');
      percResto = percResto.replaceAll('/', r'\').replaceAll(RegExp(r'^\\+|\\+$'), '');
    } else {
      cleanBase = cleanBase.replaceAll(r'\', '/').replaceAll(RegExp(r'/+$'), '');
      percResto = percResto.replaceAll(r'\', '/').replaceAll(RegExp(r'^/+|/+$'), '');
    }

    final fullPath = p.join(cleanBase, percResto, volume);

    try {
      final fileType = await FileSystemEntity.type(fullPath);
      if (fileType != FileSystemEntityType.notFound) {
        if (fileType == FileSystemEntityType.directory) {
          if (Platform.isWindows) await Process.run('explorer.exe', [fullPath]);
        } else {
          final isPdf = fullPath.toLowerCase().endsWith('.pdf') || tipoMulti.toUpperCase().contains('PDF');

          if (isPdf && context.mounted) {
            // 🔴 DISTINZIONE DI PIATTAFORMA
            if (Platform.isWindows) {
              // 🪟 WINDOWS: USA ACROBAT/VIEWER ESTERNO
              debugPrint('🪟 Windows: apertura PDF con viewer esterno');
              await OpenerPlatformInterface.instance.openPdf(
                context: context,
                filePath: fullPath,
                page: page,
              );
            } else {
              // 📱 ANDROID/MOBILE: USA SYNCFUSION
              debugPrint('📱 Android: apertura PDF con Syncfusion');
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => Scaffold(
                    appBar: AppBar(
                      title: Text(volume),
                      backgroundColor: Colors.white30,
                    ),
                    body: PdfViewerSfWidget(
                      pdfPath: fullPath,
                      initialPage: page > 0 ? page : 1,
                      title: volume,
                    ),
                  ),
                ),
              );
            }
          } else {
            // Apertura esterna per altri tipi di file
            await OpenerPlatformInterface.instance.openPdf(
              context: context,
              filePath: fullPath,
              page: page,
            );
          }
        }
      } else {
        debugPrint('File non trovato: $fullPath');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('File non trovato:\n$fullPath'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Errore apertura: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Errore apertura: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  static String getTipoMultiFromRow(Map<String, dynamic> rowData, {String defaultValue = 'PDF'}) {
    final lowerCaseRowData = {for (var k in rowData.keys) k.toLowerCase(): rowData[k]};
    return lowerCaseRowData['tipomulti']?.toString() ?? lowerCaseRowData['tipodocu']?.toString() ?? defaultValue;
  }
}