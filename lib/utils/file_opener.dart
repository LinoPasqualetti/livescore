// lib/utils/file_opener.dart - VERSIONE COMPLETA
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';
import 'package:livescore/main.dart'; // Per accedere a databaseService
import 'package:livescore/platform/opener_platform_interface.dart';
import 'package:url_launcher/url_launcher.dart'; // Per aprire URL su Android/iOS

class FileOpener {
  /// Apre un file (PDF o qualsiasi altro tipo) o una directory
  static Future<void> openFile({
    required BuildContext context,
    required String percResto,
    required String volume,
    required String tipoMulti,
    int page = 1,
    bool showSuccessMessage = true, // Opzione per mostrare messaggi di successo
  }) async {
    debugPrint('📁 FILE OPENER - Apertura file/directory');
    debugPrint('📁 Tipo: $tipoMulti | Volume: $volume | Pagina: $page');

    // 1. Leggi il percorso base DIRETTAMENTE dal DatabaseService
    String cleanBase = databaseService.percorsoPdf.trim();
    String cleanResto = percResto.trim();

    // Fallback di sicurezza estrema
    if (cleanBase.isEmpty) {
      debugPrint('⚠️ percorsoPdf nel service è VUOTO. Tento recupero da gPercorsoPdf.');
      cleanBase = gPercorsoPdf.trim();
    }

    if (cleanBase.isEmpty) {
      debugPrint('❌ ERRORE: Nessun percorso PDF configurato nel sistema.');

      if (context.mounted) {
        _showTemporaryError(
          context,
          'Errore: Percorso base non configurato. Vai in Impostazioni.',
          backgroundColor: Colors.red,
        );
      }
      return;
    }

    // 2. Normalizzazione separatori
    if (Platform.isWindows) {
      cleanBase = cleanBase.replaceAll('/', r'\');
      cleanResto = cleanResto.replaceAll('/', r'\');
      cleanBase = cleanBase.replaceAll(RegExp(r'\\+$'), '');
      cleanResto = cleanResto.replaceAll(RegExp(r'^\\+|\\+$'), '');
    } else {
      cleanBase = cleanBase.replaceAll(r'\', '/');
      cleanResto = cleanResto.replaceAll(r'\', '/');
      cleanBase = cleanBase.replaceAll(RegExp(r'/+$'), '');
      cleanResto = cleanResto.replaceAll(RegExp(r'^/+|/+$'), '');
    }

    debugPrint('📍 Base: "$cleanBase"');
    debugPrint('📍 Resto: "$cleanResto"');
    debugPrint('📦 Volume: "$volume"');

    // 3. Composizione percorso
    final fullPath = p.join(cleanBase, cleanResto, volume);
    debugPrint('🛣️ Percorso finale: "$fullPath"');

    // 4. Verifica esistenza e apertura
    try {
      final fileType = await FileSystemEntity.type(fullPath);

      if (fileType != FileSystemEntityType.notFound) {
        debugPrint('✅ Elemento trovato ($fileType). Apertura in corso...');

        if (fileType == FileSystemEntityType.directory) {
          // Se è una directory, apriamo con il file manager
          await _openDirectory(fullPath);

          if (showSuccessMessage && context.mounted) {
            _showTemporarySuccess(
              context,
              'Cartella aperta con successo',
            );
          }
        } else {
          // Se è un file, determiniamo il tipo e apriamo in modo appropriato
          await _openFileByType(
            context: context,
            fullPath: fullPath,
            tipoMulti: tipoMulti,
            page: page,
            showSuccessMessage: showSuccessMessage,
          );
        }
      } else {
        debugPrint('❌ File NON trovato in: $fullPath');

        if (context.mounted) {
          _showFileNotFoundError(context, volume, fullPath);
        }
      }
    } catch (e) {
      debugPrint('💥 Errore apertura: $e');

      if (context.mounted) {
        _showTemporaryError(
          context,
          'Errore durante l\'apertura: ${e.toString().split('\n').first}',
          backgroundColor: Colors.red,
        );
      }
    }
  }

  /// Apre una directory con il file manager nativo
  static Future<void> _openDirectory(String path) async {
    debugPrint('📂 Apertura directory: $path');

    if (Platform.isWindows) {
      await Process.run('explorer.exe', [path]);
    } else if (Platform.isAndroid) {
      // Su Android, possiamo usare un intent
      final uri = Uri.file(path);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        debugPrint('❌ Impossibile aprire la directory su Android');
      }
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [path]);
    } else if (Platform.isMacOS) {
      await Process.run('open', [path]);
    } else {
      debugPrint('⚠️ Apertura directory non supportata su questa piattaforma');
    }
  }

  /// Apre un file in base al suo tipo
  static Future<void> _openFileByType({
    required BuildContext context,
    required String fullPath,
    required String tipoMulti,
    required int page,
    bool showSuccessMessage = true,
  }) async {
    final fileExtension = p.extension(fullPath).toLowerCase();
    final tipo = tipoMulti.toUpperCase();

    debugPrint('📄 Tipo file: $tipo | Estensione: $fileExtension');

    // Gestione PDF (usando il visualizzatore interno)
    if (tipo.contains('PDF') || fileExtension == '.pdf') {
      int effectivePage = (page <= 0) ? 1 : page;

      await OpenerPlatformInterface.instance.openPdf(
        context: context,
        filePath: fullPath,
        page: effectivePage,
      );

      if (showSuccessMessage && context.mounted) {
        _showTemporarySuccess(
          context,
          page > 1 ? 'PDF aperto a pagina $effectivePage' : 'PDF aperto con successo',
          duration: Duration(seconds: 2),
        );
      }
    }
    // Gestione immagini
    else if (tipo.contains('IMMAGINE') ||
        fileExtension == '.jpg' ||
        fileExtension == '.jpeg' ||
        fileExtension == '.png' ||
        fileExtension == '.gif' ||
        fileExtension == '.bmp') {

      if (Platform.isAndroid || Platform.isIOS) {
        // Su mobile, potresti usare un visualizzatore di immagini
        debugPrint('🖼️ Apertura immagine su mobile: $fullPath');
        // TODO: Implementa visualizzatore immagini per mobile se necessario
        _openWithPlatformDefault(fullPath);
      } else {
        // Su desktop, apri con l'app predefinita
        _openWithPlatformDefault(fullPath);
      }
    }
    // Gestione documenti Office
    else if (fileExtension == '.doc' ||
        fileExtension == '.docx' ||
        fileExtension == '.xls' ||
        fileExtension == '.xlsx' ||
        fileExtension == '.ppt' ||
        fileExtension == '.pptx') {

      debugPrint('📝 Apertura documento Office: $fullPath');
      _openWithPlatformDefault(fullPath);

      if (showSuccessMessage && context.mounted) {
        _showTemporarySuccess(
          context,
          'Documento aperto con successo',
          duration: Duration(seconds: 2),
        );
      }
    }
    // Gestione file di testo
    else if (fileExtension == '.txt' ||
        fileExtension == '.csv' ||
        fileExtension == '.xml' ||
        fileExtension == '.json') {

      debugPrint('📝 Apertura file di testo: $fullPath');

      if (Platform.isAndroid || Platform.isIOS) {
        // Su mobile, potresti voler mostrare il contenuto nell'app
        await _showTextFileContent(context, fullPath);
      } else {
        // Su desktop, apri con l'app predefinita
        _openWithPlatformDefault(fullPath);
      }
    }
    // Altri tipi di file (apertura con app predefinita)
    else {
      debugPrint('🔧 Apertura file generico: $fullPath');
      _openWithPlatformDefault(fullPath);

      if (showSuccessMessage && context.mounted) {
        _showTemporarySuccess(
          context,
          'File aperto con successo',
          duration: Duration(seconds: 2),
        );
      }
    }
  }

  /// Apre un file con l'app predefinita del sistema
  static Future<void> _openWithPlatformDefault(String path) async {
    debugPrint('🚀 Apertura con app predefinita: $path');

    if (Platform.isAndroid || Platform.isIOS) {
      // Su mobile, usa url_launcher
      final uri = Uri.file(path);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        debugPrint('❌ Impossibile aprire il file: $path');
      }
    } else if (Platform.isWindows) {
      await Process.run('cmd', ['/c', 'start', '', path]);
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [path]);
    } else if (Platform.isMacOS) {
      await Process.run('open', [path]);
    }
  }

  /// Mostra il contenuto di un file di testo in un dialog (per mobile)
  static Future<void> _showTextFileContent(BuildContext context, String path) async {
    try {
      final file = File(path);
      final content = await file.readAsString();
      final fileName = p.basename(path);

      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(fileName),
            content: Container(
              width: double.maxFinite,
              height: MediaQuery.of(context).size.height * 0.6,
              child: SingleChildScrollView(
                child: SelectableText(
                  content,
                  style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('CHIUDI'),
              ),
              TextButton(
                onPressed: () {
                  // Copia negli appunti
                  // Clipboard.setData(ClipboardData(text: content));
                  // ScaffoldMessenger.of(context).showSnackBar(
                  //   SnackBar(content: Text('Contenuto copiato negli appunti')),
                  // );
                  Navigator.pop(context);
                },
                child: const Text('COPIA'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Errore lettura file testo: $e');
      _openWithPlatformDefault(path); // Fallback all'apertura normale
    }
  }

  // FUNZIONI DI FEEDBACK TEMPORANEO (SnackBar)

  static void _showTemporaryError(
      BuildContext context,
      String message, {
        Color backgroundColor = Colors.red,
        Duration duration = const Duration(seconds: 4),
      }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: backgroundColor,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(
          bottom: MediaQuery.of(context).size.height * 0.1,
          left: 20,
          right: 20,
        ),
      ),
    );
  }

  static void _showTemporarySuccess(
      BuildContext context,
      String message, {
        Duration duration = const Duration(seconds: 2),
      }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(
          bottom: MediaQuery.of(context).size.height * 0.1,
          left: 20,
          right: 20,
        ),
      ),
    );
  }

  static void _showFileNotFoundError(BuildContext context, String volume, String fullPath) {
    final snackBar = SnackBar(
      content: Text('File non trovato: $volume'),
      backgroundColor: Colors.orange[800],
      duration: const Duration(seconds: 6),
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.only(
        bottom: MediaQuery.of(context).size.height * 0.1,
        left: 20,
        right: 20,
      ),
      action: SnackBarAction(
        label: 'DETTAGLI',
        textColor: Colors.white,
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Percorso non trovato'),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Il sistema ha cercato il file in:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 10),
                    Container(
                      padding: EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: SelectableText(
                        fullPath,
                        style: TextStyle(fontFamily: 'monospace', fontSize: 12),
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
            ),
          );
        },
      ),
    );

    ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }

  /// Utility per ottenere il tipoMulti da una riga di dati
  static String getTipoMultiFromRow(Map<String, dynamic> rowData, {String defaultValue = 'PDF'}) {
    final lowerCaseRowData = {for (var k in rowData.keys) k.toLowerCase(): rowData[k]};
    final tipoMulti = lowerCaseRowData['tipomulti'] as String?;
    if (tipoMulti != null && tipoMulti.isNotEmpty) return tipoMulti;
    final tipoDocu = lowerCaseRowData['tipodocu'] as String?;
    if (tipoDocu != null && tipoDocu.isNotEmpty) return tipoDocu;
    return defaultValue;
  }

  /// Pulisce tutti i messaggi temporanei
  static void clearAllMessages(BuildContext context) {
    ScaffoldMessenger.of(context).clearSnackBars();
  }

  /// Verifica se un file esiste senza aprirlo
  static Future<bool> checkFileExists({
    required String percResto,
    required String volume,
  }) async {
    try {
      String cleanBase = databaseService.percorsoPdf.trim();
      if (cleanBase.isEmpty) cleanBase = gPercorsoPdf.trim();

      if (cleanBase.isEmpty) return false;

      // Normalizzazione separatori
      if (Platform.isWindows) {
        cleanBase = cleanBase.replaceAll('/', r'\');
        percResto = percResto.replaceAll('/', r'\');
        cleanBase = cleanBase.replaceAll(RegExp(r'\\+$'), '');
        percResto = percResto.replaceAll(RegExp(r'^\\+|\\+$'), '');
      } else {
        cleanBase = cleanBase.replaceAll(r'\', '/');
        percResto = percResto.replaceAll(r'\', '/');
        cleanBase = cleanBase.replaceAll(RegExp(r'/+$'), '');
        percResto = percResto.replaceAll(RegExp(r'^/+|/+$'), '');
      }

      final fullPath = p.join(cleanBase, percResto, volume);
      final fileType = await FileSystemEntity.type(fullPath);

      return fileType != FileSystemEntityType.notFound;
    } catch (e) {
      debugPrint('❌ Errore verifica esistenza file: $e');
      return false;
    }
  }
}