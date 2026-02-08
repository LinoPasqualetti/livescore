// lib/services/pdf_real_extractor_windows.dart
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

class PdfRealExtractorWindows {

// METODO PRINCIPALE PER ESTRARRE L'OUTLINE - VERSIONE MIGLIORATA
  Future<List<Map<String, dynamic>>> extractRealOutlineFromPdf(File pdfFile) async {
    debugPrint('🔍 INIZIO Estrazione outline da PDF: ${pdfFile.path}');

    try {
      // LEGGI IL FILE PDF
      final bytes = await pdfFile.readAsBytes();
      String pdfText;

      try {
        pdfText = utf8.decode(bytes, allowMalformed: true);
      } catch (_) {
        pdfText = latin1.decode(bytes, allowInvalid: true);
      }

      debugPrint('📄 Dimensione testo PDF: ${pdfText.length} caratteri');

      // CERCA TUTTI I TITOLI CON PATTERN SEMPLICI
      final sections = await _extractAllBookmarksSimple(pdfText, pdfFile);

      if (sections.isNotEmpty) {
        debugPrint('\n✅ TROVATI ${sections.length} SEGNALIBRI:');
        for (int i = 0; i < sections.length && i < 20; i++) {
          final section = sections[i];
          debugPrint('   ${i + 1}. "${section['titolo']}" - Pag. ${section['pagina']}');
        }
        return sections;
      }

      // FALLBACK
      debugPrint('⚠️ Nessun segnalibro trovato, generazione struttura base');
      return _generateFallbackStructure(pdfFile);

    } catch (e) {
      debugPrint('❌ Errore estrazione: $e');
      return _generateFallbackOutline(pdfFile);
    }
  }

// ================= ANALISI SEGNALIBRI CON TRACCIA DETTAGLIATA - VERSIONE DEFINITIVA =================
  Future<Map<String, dynamic>> _analyzeBookmarksWithTrace(File pdfFile) async {
    final List<Map<String, dynamic>> sections = [];
    final Map<String, dynamic> stats = {
      'total_bookmarks': 0,
      'patterns_found': 0,
      'outline_objects': 0,
      'page_references': 0,
      'errors': 0,
    };

    try {
      final bytes = await pdfFile.readAsBytes();
      String pdfText;

      try {
        pdfText = utf8.decode(bytes, allowMalformed: true);
      } catch (_) {
        pdfText = latin1.decode(bytes, allowInvalid: true);
      }

      debugPrint('   📄 Dimensione testo PDF: ${pdfText.length} caratteri');

      // 1. ANALISI OGGETTO OUTLINES PRINCIPALE
      debugPrint('\n   🔍 [1/3] Analisi oggetto Outlines principale...');
      final outlinesMatch = RegExp(r'/Outlines\s+(\d+)\s+\d+\s+R').firstMatch(pdfText);

      if (outlinesMatch != null) {
        final outlinesObjNum = outlinesMatch.group(1);
        stats['outline_objects'] = 1;
        debugPrint('      ✅ Trovato: /Outlines $outlinesObjNum 0 R');

        // Analisi dettagliata dell'oggetto Outlines
        _analyzeOutlineObjectDetails(pdfText, outlinesObjNum!, sections, stats);
      } else {
        debugPrint('      ❌ Nessun oggetto /Outlines trovato');
      }

      // 2. RICERCA TUTTI I TITOLI NEL PDF
      debugPrint('\n   🔍 [2/3] Ricerca tutti i titoli nel PDF...');
      final titlePatterns = [
        {'pattern': RegExp(r'/Title\s*\(([^)]+)\)'), 'name': 'Title(...)'},
        {'pattern': RegExp(r'/Title\s*<([^>]+)>'), 'name': 'Title<...>'},
        {'pattern': RegExp(r'/Bookmark\s*\(([^)]+)\)'), 'name': 'Bookmark(...)'},
        {'pattern': RegExp(r'/BM\s*\(([^)]+)\)'), 'name': 'BM(...)'},
        {'pattern': RegExp(r'/T\s*\(([^)]+)\)'), 'name': 'T(...)'},
      ];

      for (final patternInfo in titlePatterns) {
        final pattern = patternInfo['pattern'] as RegExp;
        final patternName = patternInfo['name'] as String;
        final matches = pattern.allMatches(pdfText);

        if (matches.isNotEmpty) {
          stats['patterns_found']++;
          debugPrint('      ✅ Pattern $patternName: ${matches.length} occorrenze');

          int extracted = 0;
          for (final match in matches.take(50)) {
            final title = match.group(1);
            if (title != null && title.isNotEmpty) {
              final cleanedTitle = _cleanPdfText(title);

              if (_isValidBookmarkTitle(cleanedTitle)) {
                // CORREZIONE: USA UN METODO MIGLIORATO PER TROVARE PAGINE
                final pageNum = await _findRealPageNumberForBookmark(pdfFile, pdfText, match.start);

                sections.add({
                  'titolo': cleanedTitle,
                  'pagina': pageNum,
                  'livello': _determineBookmarkLevel(pdfText, match.start),
                  'tipo': 'bookmark',
                  'fonte': patternName,
                  'posizione': match.start,
                });

                extracted++;
                stats['total_bookmarks']++;

                if (extracted <= 3) {
                  debugPrint('         📝 "$cleanedTitle" (pag. $pageNum, pos: ${match.start})');
                }
              }
            }
          }

          if (extracted > 3) {
            debugPrint('         ... e altri ${extracted - 3} titoli');
          }
        }
      }

      // 3. RICERCA RIFERIMENTI A PAGINA CON METODO AGGIORNATO
      debugPrint('\n   🔍 [3/3] Ricerca riferimenti a pagina...');

      // Conta TUTTI i riferimenti a pagine nel PDF
      final pagePatterns = [
        RegExp(r'/Page\s+(\d+)\s+\d+\s+R'),
        RegExp(r'/P\s+(\d+)\s+\d+\s+R'),
        RegExp(r'/Type\s*/Page'),
        RegExp(r'/Pages\s+(\d+)\s+\d+\s+R'),
      ];

      int totalPageRefs = 0;
      for (final pattern in pagePatterns) {
        final matches = pattern.allMatches(pdfText);
        if (matches.isNotEmpty) {
          totalPageRefs += matches.length;
          debugPrint('      🔍 Pattern ${pattern.pattern}: ${matches.length} occorrenze');
        }
      }

      stats['page_references'] = totalPageRefs;
      debugPrint('      📊 Totale riferimenti a pagine: $totalPageRefs');

      // Analizza la struttura delle pagine
      await _analyzePageStructure(pdfFile, stats);

      debugPrint('\n   ✅ Analisi segnalibri completata');
      return {
        'sections': sections,
        'stats': stats,
      };

    } catch (e) {
      debugPrint('   ❌ Errore analisi segnalibri: $e');
      stats['errors']++;
      return {
        'sections': sections,
        'stats': stats,
      };
    }
  }

// ================= METODO SEMPLICE PER TROVARE SEGNALIBRI =================
  Future<List<Map<String, dynamic>>> _extractAllBookmarksSimple(String pdfText, File pdfFile) async {
    final List<Map<String, dynamic>> sections = [];

    debugPrint('\n🔍 CERCANDO SEGNALIBRI...');

// PATTERN PRINCIPALI PER SEGNALIBRI PDF - VERSIONE COMPLETA
    final patterns = [
      {'regex': RegExp(r'/Title\s*\(([^)]+)\)'), 'name': 'Title(...)'},
      {'regex': RegExp(r'/Title\s*<([^>]+)>'), 'name': 'Title<...>'}, // Formato hex
      {'regex': RegExp(r'/T\s*\(([^)]+)\)'), 'name': 'T(...)'},
      {'regex': RegExp(r'/T\s*<([^>]+)>'), 'name': 'T<...>'}, // Formato hex
      {'regex': RegExp(r'/Bookmark\s*\(([^)]+)\)'), 'name': 'Bookmark(...)'},
      {'regex': RegExp(r'/BM\s*\(([^)]+)\)'), 'name': 'BM(...)'},
      {'regex': RegExp(r'/Dest\s*\[.*?/(?:Title|T|BM)\s*\(([^)]+)\)', dotAll: true), 'name': 'Dest[...]'},
      {'regex': RegExp(r'/A\s*\[.*?/(?:Title|T)\s*\(([^)]+)\)', dotAll: true), 'name': 'A[...]'},
    ];

    // Conta i Type/Page per stimare le pagine
    final typePageMatches = RegExp(r'/Type\s*/Page').allMatches(pdfText);
    final totalTypePages = typePageMatches.length;
    debugPrint('📊 Type/Page trovati: $totalTypePages');

    List<int> pagePositions = [];
    for (final match in typePageMatches) {
      pagePositions.add(match.start);
    }

    int totalBookmarks = 0;
    int skippedBinary = 0;

    for (final patternInfo in patterns) {
      final pattern = patternInfo['regex'] as RegExp;
      final patternName = patternInfo['name'] as String;

      final matches = pattern.allMatches(pdfText);

      if (matches.isNotEmpty) {
        debugPrint('✅ Pattern $patternName: ${matches.length} occorrenze');

        for (final match in matches) {
          final rawTitle = match.group(1);
          if (rawTitle != null && rawTitle.isNotEmpty) {

            // DEBUG: mostra solo i primi 3 raw
            if (totalBookmarks < 3) {
              _debugRawData(rawTitle, match.start);
            }

            // FILTRA DATI BINARI PRIMA DI PULIRE
            if (_isBinaryData(rawTitle)) {
              skippedBinary++;
              if (skippedBinary <= 5) {
                debugPrint('   ⚠️ Saltato: dati binari rilevati (pos: ${match.start}, lunghezza: ${rawTitle.length})');
              }
              continue; // Salta questo match
            }

            String title = _cleanPdfTextSimple(rawTitle);
            // Se il titolo contiene ancora caratteri di sostituzione, prova a decodificare meglio
            if (title.contains('�')) {
// Prova decodifica alternativa
              final altTitle = _decodePdfTextAlternative(rawTitle);
              if (altTitle.isNotEmpty && !altTitle.contains('�')) {
                title = altTitle;
                debugPrint('   🔧 Titolo corretto: "$altTitle" (originale: "$rawTitle")');
              }
            }

            // FILTRO MIGLIORATO
            if (_isValidBookmarkTitle(title)) {

              // CALCOLA PAGINA
              int pageNum = 1;

              if (pagePositions.isNotEmpty) {
                // Trova la pagina più vicina
                int closestDist = 1000000;
                for (int i = 0; i < pagePositions.length; i++) {
                  final dist = (match.start - pagePositions[i]).abs();
                  if (dist < closestDist) {
                    closestDist = dist;
                    pageNum = i + 1;
                  }
                }
              }

              // Limita a 1000 pagine
              if (pageNum > 1000) pageNum = 1000;

              sections.add({
                'titolo': title,
                'pagina': pageNum,
                'livello': 1,
                'tipo': 'bookmark',
                'fonte': patternName,
                'posizione': match.start,
              });

              totalBookmarks++;

              if (totalBookmarks <= 10) {
                debugPrint('   📝 "$title" (pag. $pageNum, pos: ${match.start})');
              }
            } else {
              if (totalBookmarks < 3) {
                debugPrint('   ⚠️ Scartato: testo non valido dopo pulizia (lunghezza: ${title.length})');
              }
            }
          }
        }
      }
    }

    if (skippedBinary > 0) {
      debugPrint('   📊 Dati binari saltati: $skippedBinary');
    }

    debugPrint('📊 Totale segnalibri estratti: $totalBookmarks');

    // RIMUOVI DUPLICATI E ORDINA
    return _removeDuplicatesAndSort(sections);
  }
// ================= ANALISI AVANZATA DEI SEGNALIBRI =================
  Future<List<Map<String, dynamic>>> _extractAllBookmarksAdvanced(String pdfText, File pdfFile) async {
    final List<Map<String, dynamic>> sections = [];

    debugPrint('\n🔍 ANALISI AVANZATA SEGNALIBRI...');

    // 1. Cerca oggetto Outlines principale
    debugPrint('📖 Cercando struttura Outlines...');
    final outlinesMatch = RegExp(r'/Outlines\s+(\d+)\s+\d+\s+R').firstMatch(pdfText);
    if (outlinesMatch != null) {
      final outlinesObjNum = outlinesMatch.group(1);
      debugPrint('   ✅ Outlines trovato: oggetto $outlinesObjNum');

      // Analizza la catena degli outline
      _analyzeOutlineChain(pdfText, outlinesObjNum!, sections);
    }

    // 2. Cerca con pattern standard
    debugPrint('🔍 Cercando con pattern standard...');
    final standardSections = await _extractAllBookmarksSimple(pdfText, pdfFile);
    sections.addAll(standardSections);

    // 3. Cerca in oggetti specifici
    debugPrint('🔍 Cercando in oggetti specifici...');

    // Cerca oggetti che potrebbero contenere segnalibri
    final objPattern = RegExp(r'(\d+)\s+0\s+obj.*?/Title\s*\(([^)]+)\).*?endobj', dotAll: true);
    final objMatches = objPattern.allMatches(pdfText).take(50); // Limita

    for (final match in objMatches) {
      final objNum = match.group(1);
      final rawTitle = match.group(2);

      if (rawTitle != null && rawTitle.isNotEmpty) {
        final title = _cleanPdfTextSimple(rawTitle);

        if (title.length >= 2 && _containsValidText(title)) {
          final pageNum = _estimatePageFromPosition(pdfText, match.start);

          sections.add({
            'titolo': title,
            'pagina': pageNum.clamp(1, 90), // PDF ha 90 pagine
            'livello': 1,
            'tipo': 'object_bookmark',
            'fonte': 'object_$objNum',
            'posizione': match.start,
          });

          debugPrint('   📝 Trovato in oggetto $objNum: "$title" (pag. $pageNum)');
        }
      }
    }

    // 4. Rimuovi duplicati e ordina
    return _removeDuplicatesAndSortAdvanced(sections);
  }
// ================= DECODIFICA TESTO PDF MIGLIORATA =================
  String _decodePdfText(String rawText) {
    try {
      String text = rawText;

      // 1. Decodifica codici ottali (es: \303\251 = é)
      text = text.replaceAllMapped(RegExp(r'\\(\d{2,3})'), (match) {
        try {
          final code = int.parse(match.group(1)!);
          // Accetta range più ampio per caratteri UTF-8
          if (code >= 32 && code <= 0x10FFFF) {
            return String.fromCharCode(code);
          }
          return ' ';
        } catch (_) { return ' '; }
      });

      // 2. Gestisci sequenze UTF-8 multi-byte (es: \303\251 = é)
      // Pattern per sequenze come \303\251
      text = text.replaceAllMapped(RegExp(r'\\303\\251'), (_) => 'é');
      text = text.replaceAllMapped(RegExp(r'\\303\\241'), (_) => 'á');
      text = text.replaceAllMapped(RegExp(r'\\303\\261'), (_) => 'ñ');
      text = text.replaceAllMapped(RegExp(r'\\303\\263'), (_) => 'ó');
      text = text.replaceAllMapped(RegExp(r'\\303\\255'), (_) => 'í');
      text = text.replaceAllMapped(RegExp(r'\\303\\272'), (_) => 'ú');
      text = text.replaceAllMapped(RegExp(r'\\303\\271'), (_) => 'ù');
      text = text.replaceAllMapped(RegExp(r'\\303\\240'), (_) => 'à');

      // 3. Gestisci caratteri hex (es: <E1> = á)
      text = text.replaceAllMapped(RegExp(r'<([0-9A-F]{2})>', caseSensitive: false), (match) {
        try {
          final hex = match.group(1)!;
          final code = int.parse(hex, radix: 16);
          return String.fromCharCode(code);
        } catch (_) { return ' '; }
      });

      // 4. Decodifica UTF-8 manualmente per sequenze corrotte
      final bytes = utf8.encode(text);
      String decoded;
      try {
        decoded = utf8.decode(bytes, allowMalformed: false);
      } catch (_) {
        decoded = latin1.decode(bytes, allowInvalid: true);
      }

      // 5. Rimuovi caratteri di sostituzione Unicode (� = 0xFFFD)
      decoded = decoded.replaceAll(String.fromCharCode(0xFFFD), '');

      return decoded;
    } catch (_) {
      return rawText;
    }
  }
  // ================= DECODIFICA ALTERNATIVA =================
  String _decodePdfTextAlternative(String text) {
    try {
// Prova diverse codifiche
      final encodings = [
        'utf-8',
        'latin1',
        'windows-1252',
        'iso-8859-1',
        'iso-8859-15',
      ];

      for (final encoding in encodings) {
        try {
          final bytes = latin1.encode(text); // Parti da latin1
          String decoded;

          if (encoding == 'utf-8') {
            decoded = utf8.decode(bytes, allowMalformed: true);
          } else if (encoding == 'latin1') {
            decoded = latin1.decode(bytes, allowInvalid: true);
          } else {
// Per altre codifiche, usa un approccio semplice
            decoded = String.fromCharCodes(bytes);
          }

// Se non contiene caratteri di sostituzione, usalo
          if (!decoded.contains('�') &&
              !decoded.contains(String.fromCharCode(0xFFFD))) {
            return decoded;
          }
        } catch (_) {
          continue;
        }
      }

// Fallback: rimuovi caratteri non validi
      return text.replaceAll(RegExp(r'[^\x20-\x7E\u00C0-\u024F]'), ' ');

    } catch (_) {
      return text;
    }
  }
  // ================= CORREGGI CARATTERI ACCENTATI =================
  String _fixAccentedCharacters(String text) {
    String fixed = text;

    // Correggi errori comuni di encoding
    final corrections = {
      '�': '',           // Rimuovi carattere di sostituzione
      'Ã¡': 'á', 'Ã©': 'é', 'Ã­': 'í', 'Ã³': 'ó', 'Ãº': 'ú', 'Ã±': 'ñ',
      'Ã': 'í',          // Correzione comune
      'Â¿': '¿', 'Â¡': '¡',
      'Ã': 'Á', 'Ã‰': 'É', 'Ã': 'Í', 'Ã“': 'Ó', 'Ãš': 'Ú', 'Ã‘': 'Ñ',
      'Ã€': 'À', 'Ãˆ': 'È', 'ÃŒ': 'Ì', 'Ã’': 'Ò', 'Ã™': 'Ù',
      'Ã¢': 'â', 'Ãª': 'ê', 'Ã®': 'î', 'Ã´': 'ô', 'Ã»': 'û',
      'Ã£': 'ã', 'Ãµ': 'õ',
      'Ã¤': 'ä', 'Ã«': 'ë', 'Ã¯': 'ï', 'Ã¶': 'ö', 'Ã¼': 'ü',
      'Ã§': 'ç',
    };

    for (final wrong in corrections.keys) {
      if (fixed.contains(wrong)) {
        fixed = fixed.replaceAll(wrong, corrections[wrong]!);
      }
    }

    // Correggi "nac�" -> "nací"
    if (fixed.contains('nac�')) {
      fixed = fixed.replaceAll('nac�', 'nací');
    }
    if (fixed.contains('nacï')) {
      fixed = fixed.replaceAll('nacï', 'nací');
    }

    return fixed;
  }
  // ================= PULIZIA TESTO DEFINITIVA =================
  String _cleanPdfTextSimple(String text) {
    try {
      if (text.isEmpty) return '';

      // PRIMA: decodifica il testo
      String cleaned = _decodePdfText(text);

      // Costruisci stringa con solo caratteri validi
      final result = StringBuffer();

      for (final rune in cleaned.runes) {
        // ACCETTA:
        // - Lettere (A-Z, a-z, accentate)
        // - Numeri (0-9)
        // - Spazi (32, 160)
        // - Punteggiatura comune
        // - Caratteri musicali comuni

        if ((rune >= 65 && rune <= 90) ||  // A-Z
            (rune >= 97 && rune <= 122) || // a-z
            (rune >= 48 && rune <= 57) ||  // 0-9
            rune == 32 || rune == 160 ||   // Spazi
            rune == 44 || rune == 46 ||    // , .
            rune == 33 || rune == 63 ||    // ! ?
            rune == 58 || rune == 59 ||    // : ;
            rune == 45 || rune == 95 ||    // - _
            rune == 40 || rune == 41 ||    // ( )
            rune == 91 || rune == 93 ||    // [ ]
            rune == 39 || rune == 34 ||    // ' "
            rune == 47 || rune == 92 ||    // / \
            rune == 35 || rune == 38 ||    // # &
            rune == 37 || rune == 42 ||    // % *
            rune == 43 || rune == 61 ||    // + =
            rune == 60 || rune == 62 ||    // < >
            rune == 124 ||                 // |
            (rune >= 192 && rune <= 255) || // Lettere accentate latine
            (rune >= 0x100 && rune <= 0x17F) || // Lettere accentate estese
            rune == 0xE1 || rune == 0xE9 || // á é
            rune == 0xED || rune == 0xF3 || // í ó
            rune == 0xFA || rune == 0xF1) { // ú ñ
          result.writeCharCode(rune);
        }
        // Ignora caratteri di controllo
        else if (rune < 32 || rune == 127) {
          continue;
        }
        // Altri caratteri - sostituisci con spazio se stampabile
        else if (rune <= 0xFFFF) {
          result.write(' ');
        }
      }

      cleaned = result.toString();

      // Normalizza spazi
      cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();

      // Se il testo finisce con spazi o punteggiatura strana, pulisci
      cleaned = cleaned.replaceAll(RegExp(r'[^\w\sÀ-ÿ]$'), '');

      return cleaned;
    } catch (_) {
      // Fallback: pulizia base
      return text.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }
  }

  String _cleanDecodedText(String text) {
    // Rimuovi caratteri di controllo (0x00-0x1F, 0x7F)
    String cleaned = text.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ');

    // Rimuovi caratteri Unicode di sostituzione (FFFD)
    cleaned = cleaned.replaceAll(RegExp(r'[\uFFFD]'), ' ');

    // Mantieni solo caratteri stampabili e lettere accentate
    cleaned = cleaned.replaceAll(RegExp(r'[^\x20-\x7E\u00C0-\u00FF\u0100-\u017F]'), ' ');

    // Normalizza spazi
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();

    return cleaned;
  }


  // ================= VERIFICA SE È DATO BINARIO =================
  bool _isBinaryData(String text) {
    if (text.isEmpty) return true;

    // Conta caratteri stampabili vs non stampabili
    int printable = 0;
    int nonPrintable = 0;

    for (final char in text.runes) {
      if ((char >= 32 && char <= 126) ||  // ASCII stampabile
          (char >= 0xC0 && char <= 0xFF) || // Lettere accentate latine
          (char >= 0x41 && char <= 0x5A) || // A-Z
          (char >= 0x61 && char <= 0x7A)) { // a-z
        printable++;
      } else if (char < 32 || char == 0x7F || char == 0xFFFD) {
        nonPrintable++;
      } else {
        // Altri caratteri Unicode (potrebbero essere validi)
        printable++;
      }
    }

    // Se più del 50% sono caratteri non stampabili, probabilmente è binario
    return nonPrintable > (printable * 0.5);
  }
  // ================= VERIFICA SE TESTO È VALIDO =================
  bool _isValidText(String text) {
    if (text.isEmpty || text.length < 2) return false;

    // Conta caratteri leggibili vs caratteri "sporcizia"
    int readableChars = 0;
    int garbageChars = 0;

    for (final char in text.runes) {
      if ((char >= 65 && char <= 90) ||  // A-Z
          (char >= 97 && char <= 122) || // a-z
          (char >= 48 && char <= 57) ||  // 0-9
          char == 32 ||                  // spazio
          (char >= 192 && char <= 255)) { // lettere accentate
        readableChars++;
      } else if (char < 32 || char > 255) {
        garbageChars++;
      }
    }

    // Se più del 50% è "sporcizia", scarta
    if (garbageChars > readableChars / 2) return false;

    // Deve contenere almeno una lettera
    if (!RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]').hasMatch(text)) return false;

    return true;
  }
  // ================= VERIFICA SE CONTIENE TESTO VALIDO =================
  bool _containsValidText(String text) {
    if (text.isEmpty || text.length < 2) return false;

    // Deve contenere almeno una lettera
    if (!RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]').hasMatch(text)) return false;

    // Non deve essere principalmente punteggiatura o numeri
    final letters = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]').allMatches(text).length;
    final totalChars = text.length;

    // Almeno il 30% devono essere lettere
    if (letters < totalChars * 0.3) return false;

    // Non deve contenere parole tecniche PDF
    final techWords = ['obj', 'endobj', 'stream', 'endstream', 'xref', 'trailer'];
    for (final word in techWords) {
      if (text.toLowerCase().contains(word)) return false;
    }

    return true;
  }

// ================= RIMUOVI DUPLICATI E ORDINA =================
  List<Map<String, dynamic>> _removeDuplicatesAndSort(List<Map<String, dynamic>> sections) {
    if (sections.isEmpty) return [];

    final uniqueSections = <Map<String, dynamic>>[];
    final seen = <String>{};

    for (final section in sections) {
      final title = section['titolo'] as String;
      final page = section['pagina'] as int;
      final position = section['posizione'] as int;

      // Crea chiave unica: primi 30 caratteri + pagina
      final shortTitle = title.length > 30 ? title.substring(0, 30) : title;
      final key = '${shortTitle.toLowerCase()}_${page}_${position}';

      if (!seen.contains(key)) {
        seen.add(key);
        uniqueSections.add(section);
      }
    }

    // Ordina per pagina, poi per posizione
    uniqueSections.sort((a, b) {
      final pageA = a['pagina'] as int;
      final pageB = b['pagina'] as int;

      if (pageA != pageB) return pageA.compareTo(pageB);

      final posA = a['posizione'] as int;
      final posB = b['posizione'] as int;
      return posA.compareTo(posB);
    });

    debugPrint('📊 Sezioni uniche dopo pulizia: ${uniqueSections.length}');

    return uniqueSections;
  }
  // ================= RIMUOVI DUPLICATI AVANZATO =================
  List<Map<String, dynamic>> _removeDuplicatesAndSortAdvanced(List<Map<String, dynamic>> sections) {
    if (sections.isEmpty) return [];

    final uniqueSections = <Map<String, dynamic>>[];
    final seen = <String, Map<String, dynamic>>{}; // title -> migliore sezione

    for (final section in sections) {
      final title = (section['titolo'] as String).toLowerCase().trim();
      final page = section['pagina'] as int;
      final position = section['posizione'] as int;

      // Normalizza il titolo per confronto (rimuovi spazi, punteggiatura)
      final normalizedTitle = title.replaceAll(RegExp(r'[^\w]'), '');

      if (normalizedTitle.isEmpty) continue;

      // Cerca duplicati simili
      bool isDuplicate = false;
      for (final existingTitle in seen.keys) {
        if (_areTitlesSimilar(normalizedTitle, existingTitle)) {
          // Scegli la migliore (pagina più precisa o posizione migliore)
          final existing = seen[existingTitle]!;
          final existingPage = existing['pagina'] as int;

          // Preferisci sezioni con pagina più precisa (non 1)
          if (page != 1 && existingPage == 1) {
            seen[existingTitle] = section; // Sostituisci
          }
          // Se entrambe hanno pagina diversa da 1, scegli quella più vicina
          else if (page != 1 && existingPage != 1) {
            final pageDiff = (page - existingPage).abs();
            if (pageDiff < 3) { // Se sono vicine (entro 3 pagine)
              seen[existingTitle] = section; // Sostituisci con la più recente
            }
          }

          isDuplicate = true;
          break;
        }
      }

      if (!isDuplicate) {
        seen[normalizedTitle] = section;
      }
    }

    // Converti in lista e ordina
    uniqueSections.addAll(seen.values);

    // Ordina per pagina, poi per titolo
    uniqueSections.sort((a, b) {
      final pageA = a['pagina'] as int;
      final pageB = b['pagina'] as int;

      if (pageA != pageB) return pageA.compareTo(pageB);

      final titleA = a['titolo'] as String;
      final titleB = b['titolo'] as String;
      return titleA.compareTo(titleB);
    });

    debugPrint('📊 Sezioni uniche dopo pulizia avanzata: ${uniqueSections.length}');

    return uniqueSections;
  }

// ================= CONFRONTA TITOLI SIMILI =================
  bool _areTitlesSimilar(String title1, String title2) {
    if (title1 == title2) return true;

    // Se uno è sottostringa dell'altro
    if (title1.contains(title2) || title2.contains(title1)) return true;

    // Calcola similarità (semplice)
    final shorter = title1.length < title2.length ? title1 : title2;
    final longer = title1.length < title2.length ? title2 : title1;

    // Se la stringa più corta è almeno l'80% della più lunga e contengono caratteri simili
    if (shorter.length >= longer.length * 0.8) {
      int matches = 0;
      for (int i = 0; i < shorter.length; i++) {
        if (longer.contains(shorter[i])) matches++;
      }
      return matches >= shorter.length * 0.7; // 70% di similarità
    }

    return false;
  }
// ================= METODO CRITICO: CALCOLA PAGINE REALI =================
  Future<List<Map<String, dynamic>>> _calculateRealPageNumbers(File pdfFile, List<Map<String, dynamic>> sections) async {
    try {
      debugPrint('\n   🔢 CALCOLO NUMERI PAGINA REALI...');

      final bytes = await pdfFile.readAsBytes();
      String pdfText;

      try {
        pdfText = utf8.decode(bytes, allowMalformed: true);
      } catch (_) {
        pdfText = latin1.decode(bytes, allowInvalid: true);
      }

      // Trova TUTTI gli oggetti Page nel PDF
      final pageObjPattern = RegExp(r'/(?:Page|P)\s+(\d+)\s+\d+\s+R');
      final pageMatches = pageObjPattern.allMatches(pdfText).toList();

      debugPrint('   📄 Oggetti Page trovati: ${pageMatches.length}');

      // Se non abbiamo oggetti Page, prova con Type/Page
      if (pageMatches.isEmpty) {
        final typePagePattern = RegExp(r'/Type\s*/Page');
        final typePageMatches = typePagePattern.allMatches(pdfText);
        debugPrint('   📄 Oggetti Type/Page trovati: ${typePageMatches.length}');
      }

      // Analizza la posizione di ogni oggetto Page
      final pagePositions = <int, int>{}; // posizione -> numero pagina
      for (int i = 0; i < pageMatches.length; i++) {
        final match = pageMatches[i];
        pagePositions[match.start] = i + 1; // Pagina 1, 2, 3...
      }

      debugPrint('   📍 Posizioni oggetti Page registrate: ${pagePositions.length}');

      // Calcola pagina per ogni segnalibro
      final updatedSections = <Map<String, dynamic>>[];

      for (final section in sections) {
        final position = section['posizione'] as int? ?? 0;
        String title = section['titolo'] as String;

        // Trova la pagina più vicina a questa posizione
        int closestPage = 1;
        int minDistance = 1000000;

        for (final entry in pagePositions.entries) {
          final pagePos = entry.key;
          final pageNum = entry.value;
          final distance = (pagePos - position).abs();

          if (distance < minDistance) {
            minDistance = distance;
            closestPage = pageNum;
          }
        }

        // Limita il numero di pagina al massimo 1000
        if (closestPage > 1000) {
          closestPage = 1000;
        }

        // Se siamo molto vicini all'inizio, probabilmente è pagina 1
        if (position < 1000) {
          closestPage = 1;
        }

        final updatedSection = Map<String, dynamic>.from(section);
        updatedSection['pagina'] = closestPage;

        // Pulisci il titolo dai caratteri speciali
        title = _cleanPdfText(title);
        updatedSection['titolo'] = title;

        updatedSections.add(updatedSection);

        if (section['pagina'] != closestPage) {
          debugPrint('   🔄 Corretto: "${title}" da pag. ${section['pagina']} a pag. $closestPage');
        }
      }

      return updatedSections;

    } catch (e) {
      debugPrint('   ⚠️ Errore calcolo pagine reali: $e');
      return sections;
    }
  }

// ================= METODO PER ANALIZZARE LA STRUTTURA PAGINE =================
  Future<void> _analyzePageStructure(File pdfFile, Map<String, dynamic> stats) async {
    try {
      final bytes = await pdfFile.readAsBytes();
      String pdfText;

      try {
        pdfText = utf8.decode(bytes, allowMalformed: true);
      } catch (_) {
        pdfText = latin1.decode(bytes, allowInvalid: true);
      }

      // Cerca la root delle pagine
      final pagesRootPattern = RegExp(r'/Type\s*/Pages.*?/Count\s+(\d+)', dotAll: true);
      final pagesRootMatch = pagesRootPattern.firstMatch(pdfText);

      if (pagesRootMatch != null) {
        final pageCount = pagesRootMatch.group(1);
        debugPrint('      📊 Root Pages trovata: /Count = $pageCount');
        stats['estimated_page_count'] = int.tryParse(pageCount ?? '0') ?? 0;
      }

      // Conta gli oggetti Kids (pagine figlie)
      final kidsPattern = RegExp(r'/Kids\s*\[(.*?)\]', dotAll: true);
      final kidsMatch = kidsPattern.firstMatch(pdfText);

      if (kidsMatch != null) {
        final kidsContent = kidsMatch.group(1) ?? '';
        final kidsRefs = RegExp(r'(\d+\s+\d+\s+R)').allMatches(kidsContent);
        debugPrint('      👶 Kids trovati: ${kidsRefs.length} riferimenti');
      }

    } catch (e) {
      debugPrint('      ⚠️ Errore analisi struttura pagine: $e');
    }
  }

// ================= TROVA NUMERO PAGINA REALE PER UN SEGNALIBRO =================
  Future<int> _findRealPageNumberForBookmark(File pdfFile, String pdfText, int position) async {
    try {
      debugPrint('         🔎 Ricerca pagina per posizione $position...');

      // 1. Cerca oggetti Page vicini
      final pageObjPattern = RegExp(r'/(?:Page|P)\s+(\d+)\s+\d+\s+R');
      final pageMatches = pageObjPattern.allMatches(pdfText).toList();

      if (pageMatches.isNotEmpty) {
        // Ordina per vicinanza alla posizione
        pageMatches.sort((a, b) {
          final distA = (a.start - position).abs();
          final distB = (b.start - position).abs();
          return distA.compareTo(distB);
        });

        // Prendi il più vicino
        final closestMatch = pageMatches.first;
        final pageNum = pageMatches.indexOf(closestMatch) + 1;

        debugPrint('         📍 Pagina più vicina trovata a distanza ${(closestMatch.start - position).abs()}: pag. $pageNum');
        return pageNum;
      }

      // 2. Fallback: cerca Type/Page
      final typePagePattern = RegExp(r'/Type\s*/Page');
      final typePageMatches = typePagePattern.allMatches(pdfText).toList();

      if (typePageMatches.isNotEmpty) {
        typePageMatches.sort((a, b) {
          final distA = (a.start - position).abs();
          final distB = (b.start - position).abs();
          return distA.compareTo(distB);
        });

        final pageNum = typePageMatches.indexOf(typePageMatches.first) + 1;
        debugPrint('         📍 Type/Page più vicino: pag. $pageNum');
        return pageNum;
      }

      // 3. Fallback finale: stima in base alla posizione
      // Assumiamo che il PDF abbia circa 65 pagine (dal log)
      const estimatedTotalPages = 65;
      final textLength = pdfText.length;
      final estimatedPage = ((position / textLength) * estimatedTotalPages).ceil().clamp(1, estimatedTotalPages);

      debugPrint('         📏 Stima in base a posizione: ${(position/textLength*100).toStringAsFixed(1)}% -> pag. $estimatedPage');
      return estimatedPage;

    } catch (e) {
      debugPrint('         ⚠️ Errore ricerca pagina: $e');
      return 1;
    }
  }
// ================= ANALISI DETTAGLIATA OGGETTO OUTLINES =================
  void _analyzeOutlineObjectDetails(String pdfText, String objNum,
      List<Map<String, dynamic>> sections,
      Map<String, dynamic> stats) {
    try {
      debugPrint('      🔬 Analisi dettagliata oggetto $objNum...');

      // Cerca l'oggetto completo con approccio più robusto
      final objPattern = RegExp('$objNum\\s+0\\s+obj([\\s\\S]*?)endobj');
      final objMatch = objPattern.firstMatch(pdfText);

      if (objMatch != null) {
        final objContent = objMatch.group(1) ?? '';
        debugPrint('         📊 Contenuto oggetto: ${objContent.length} caratteri');

        // Estrai titoli con pattern robusti
        final titlePatterns = [
          RegExp(r'/Title\s*\(([^)]+)\)'),
          RegExp(r'/Title\s*<([^>]+)>'),
          RegExp(r'/T\s*\(([^)]+)\)'),
        ];

        int titleCount = 0;
        for (final pattern in titlePatterns) {
          final matches = pattern.allMatches(objContent);
          for (final match in matches) {
            final rawTitle = match.group(1) ?? '';
            final title = _cleanPdfText(rawTitle);

            if (title.isNotEmpty && _isValidBookmarkTitle(title)) {
              titleCount++;

              sections.add({
                'titolo': title,
                'pagina': 1, // Sarà corretto dopo
                'livello': 1,
                'tipo': 'outline',
                'fonte': 'outline_object',
                'posizione': match.start,
              });

              if (titleCount <= 3) {
                debugPrint('         📝 Outline: "$title"');
              }
            }
          }
        }

        debugPrint('         📝 Titoli outline totali: $titleCount');

      } else {
        debugPrint('         ❌ Oggetto Outlines non analizzabile');
      }

    } catch (e) {
      debugPrint('         ⚠️ Errore analisi oggetto Outlines: $e');
    }
  }
  // Aggiungi questo metodo TEMPORANEO per debug
  void _debugPatternSearch(String pdfText) {
    debugPrint('\n🔍 DEBUG DETTAGLIATO PATTERN:');

    // Pattern Title(...)
    final titlePattern = RegExp(r'/Title\s*\(([^)]+)\)');
    final titleMatches = titlePattern.allMatches(pdfText);

    debugPrint('✅ Pattern /Title(...): ${titleMatches.length} occorrenze');
    int count = 0;
    for (final match in titleMatches.take(10)) {
      count++;
      final raw = match.group(1) ?? '';
      final cleaned = _cleanPdfTextSimple(raw);
      debugPrint('   $count. Raw: "$raw" -> Cleaned: "$cleaned" (pos: ${match.start})');
    }

    // Pattern T(...)
    final tPattern = RegExp(r'/T\s*\(([^)]+)\)');
    final tMatches = tPattern.allMatches(pdfText);

    debugPrint('\n✅ Pattern /T(...): ${tMatches.length} occorrenze');
    count = 0;
    for (final match in tMatches.take(10)) {
      count++;
      final raw = match.group(1) ?? '';
      final cleaned = _cleanPdfTextSimple(raw);
      debugPrint('   $count. Raw: "$raw" -> Cleaned: "$cleaned" (pos: ${match.start})');
    }
  }
  // ================= DEBUG: MOSTRA I DATI RAW =================
  void _debugRawData(String rawTitle, int position) {
    debugPrint('   🔍 RAW: "${rawTitle}" (pos: $position)');
    debugPrint('      Hex: ${rawTitle.runes.map((r) => r.toRadixString(16).toUpperCase()).join(' ')}');
    debugPrint('      Dec: ${rawTitle.runes.join(' ')}');
  }

// ================= METODI DI SUPPORTO PER SEGNALIBRI - VERSIONE MIGLIORATA =================

  // ================= VERIFICA SE TESTO È UN TITOLO VALIDO =================
  bool _isValidBookmarkTitle(String title) {
    if (title.isEmpty || title.length < 2 || title.length > 100) {
      return false;
    }

    // Non deve contenere caratteri di sostituzione
    if (title.contains('�') || title.contains(String.fromCharCode(0xFFFD))) {
      return false;
    }

    // Deve contenere almeno una lettera
    if (!RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(title)) {
      return false;
    }

    // Non deve essere dati tecnici PDF
    final techPatterns = [
      'obj', 'endobj', 'stream', 'endstream',
      'xref', 'trailer', 'startxref', '/FlateDecode',
      '/Length', '/Filter', '/Type', '/Subtype'
    ];

    for (final pattern in techPatterns) {
      if (title.toLowerCase().contains(pattern.toLowerCase())) {
        return false;
      }
    }

    // Controlla rapporto lettere/non-lettere
    final letters = RegExp(r'[A-Za-zÀ-ÿ]').allMatches(title).length;
    final nonLetters = title.length - letters;

    // Almeno il 60% devono essere lettere (per titoli brevi)
    if (title.length < 10) {
      if (letters < title.length * 0.6) return false;
    }
    // Almeno il 40% devono essere lettere (per titoli lunghi)
    else {
      if (letters < title.length * 0.4) return false;
    }

    return true;
  }

  int _findPageForBookmark(String pdfText, int position) {
    try {
      // Conta tutti gli oggetti Page nel PDF
      final pageObjPattern = RegExp(r'/(?:Page|P)\s+(\d+)\s+\d+\s+R');
      final allPageMatches = pageObjPattern.allMatches(pdfText).toList();

      if (allPageMatches.isEmpty) {
        // Approccio alternativo: cerca Type/Page
        final typePagePattern = RegExp(r'/Type\s*/Page');
        final pageCount = typePagePattern.allMatches(pdfText).length;
        if (pageCount > 0) return 1;
      }

      // Trova la pagina più vicina alla posizione
      int closestPage = 1;
      int minDistance = 1000000;

      for (int i = 0; i < allPageMatches.length; i++) {
        final match = allPageMatches[i];
        final pageNum = i + 1; // Numero progressivo
        final distance = (match.start - position).abs();

        if (distance < minDistance) {
          minDistance = distance;
          closestPage = pageNum;
        }
      }

      return closestPage;
    } catch (_) {
      return 1;
    }
  }

  Future<List<Map<String, dynamic>>> _searchBookmarksInPdfStructure(File pdfFile) async {
   // _debugPatternSearch(pdfText);
    final List<Map<String, dynamic>> sections = [];

    try {
      final bytes = await pdfFile.readAsBytes();
      String pdfText;

      try {
        pdfText = utf8.decode(bytes, allowMalformed: true);
      } catch (_) {
        pdfText = latin1.decode(bytes, allowInvalid: true);
      }

      debugPrint('   📄 Analisi struttura PDF (${pdfText.length} caratteri)');

      // 1. Cerca PRIMA l'oggetto Outlines principale
      final outlinesMatch = RegExp(r'/Outlines\s+(\d+)\s+\d+\s+R').firstMatch(pdfText);

      if (outlinesMatch != null) {
        final outlinesObjNum = outlinesMatch.group(1);
        debugPrint('   📖 Oggetto Outlines trovato: $outlinesObjNum 0 R');

        // Analizza TUTTA la catena degli outline
        _analyzeOutlineChain(pdfText, outlinesObjNum!, sections);
      } else {
        debugPrint('   ❌ Nessun oggetto Outlines trovato');
      }

      // 2. Cerca TUTTI i titoli nel PDF (anche fuori dagli outline)
      debugPrint('   🔍 Cercando tutti i titoli nel PDF...');

      // Pattern COMPLETI per segnalibri PDF
      final bookmarkPatterns = [
        // Pattern standard /Title(...)
        RegExp(r'/Title\s*\(([^)]+)\)'),

        // Pattern con escape: /Title<...>
        RegExp(r'/Title\s*<([^>]+)>'),

        // Pattern per bookmark items
        RegExp(r'/Bookmark\s*\(([^)]+)\)'),
        RegExp(r'/BM\s*\(([^)]+)\)'),

        // Pattern per destinazioni con titolo
        RegExp(r'/Dest\s*\[.*?/(?:Title|BM)\s*\(([^)]+)\)', dotAll: true),

        // Pattern per oggetti con /First, /Next, /Prev
        RegExp(r'/(?:First|Next|Prev)\s+(\d+)\s+\d+\s+R.*?/Title\s*\(([^)]+)\)', dotAll: true),
      ];

      for (int i = 0; i < bookmarkPatterns.length; i++) {
        final pattern = bookmarkPatterns[i];
        final matches = pattern.allMatches(pdfText);

        if (matches.isNotEmpty) {
          debugPrint('   🔍 Pattern $i: ${matches.length} match trovati');

          int count = 0;
          for (final match in matches.take(20)) { // Limita per debug
            count++;
            final title = match.group(1);

            if (title != null && title.isNotEmpty) {
              final cleanedTitle = _cleanPdfText(title);

              if (cleanedTitle.length > 1 && !cleanedTitle.contains(' ' * 3)) {
                // Cerca pagina associata MOLTO più accuratamente
                final pageNum = _findExactPageForBookmark(pdfText, match.start, match.end);

                sections.add({
                  'titolo': cleanedTitle,
                  'pagina': pageNum,
                  'livello': _determineBookmarkLevel(pdfText, match.start),
                  'tipo': 'bookmark',
                  'fonte': 'pattern_$i',
                  'posizione': match.start,
                });

                if (count <= 5) {
                  debugPrint('      📝 Titolo: "$cleanedTitle" (pag. $pageNum, pos: ${match.start})');
                }
              }
            }
          }
        }
      }

      debugPrint('   ✅ Totale segnalibri trovati: ${sections.length}');
      return sections;

    } catch (e) {
      debugPrint('   ⚠️ Errore ricerca segnalibri: $e');
      return [];
    }
  }

// Analizza la catena completa degli outline
  void _analyzeOutlineChain(String pdfText, String startObjNum, List<Map<String, dynamic>> sections) {
    try {
      debugPrint('   🔗 Analisi catena outline a partire da oggetto $startObjNum...');

      final Set<String> processedObjects = {};
      final queue = [startObjNum];
      int depth = 0;

      while (queue.isNotEmpty && processedObjects.length < 100) { // Limita a 100 oggetti
        final currentObjNum = queue.removeAt(0);

        if (processedObjects.contains(currentObjNum)) continue;
        processedObjects.add(currentObjNum);

        // Cerca l'oggetto completo
        final objPattern = RegExp('$currentObjNum\\s+0\\s+obj(.*?)endobj', dotAll: true);
        final objMatch = objPattern.firstMatch(pdfText);

        if (objMatch != null) {
          final objContent = objMatch.group(1) ?? '';

          // Estrai titolo da questo oggetto
          final titleMatch = RegExp(r'/Title\s*\(([^)]+)\)').firstMatch(objContent);
          if (titleMatch != null) {
            final title = _cleanPdfText(titleMatch.group(1) ?? '');
            final pageNum = _findPageInOutlineObject(objContent);

            if (title.isNotEmpty) {
              sections.add({
                'titolo': title,
                'pagina': pageNum,
                'livello': depth + 1,
                'tipo': 'outline_chain',
                'fonte': 'oggetto_$currentObjNum',
              });

              debugPrint('      📖 Outline: "$title" (pag. $pageNum, livello: ${depth + 1})');
            }
          }

          // Trova oggetti collegati (/First, /Next, /Prev, /Parent)
          final linkedPatterns = [
            RegExp(r'/First\s+(\d+)\s+\d+\s+R'),
            RegExp(r'/Next\s+(\d+)\s+\d+\s+R'),
            RegExp(r'/Prev\s+(\d+)\s+\d+\s+R'),
          ];

          for (final pattern in linkedPatterns) {
            final matches = pattern.allMatches(objContent);
            for (final match in matches) {
              final linkedObjNum = match.group(1);
              if (linkedObjNum != null && !processedObjects.contains(linkedObjNum)) {
                queue.add(linkedObjNum);
              }
            }
          }
        }

        depth++;
      }

    } catch (e) {
      debugPrint('   ⚠️ Errore analisi catena outline: $e');
    }
  }

// Cerca pagina in un oggetto outline
  int _findPageInOutlineObject(String objContent) {
    try {
      // Cerca /Dest o /D con riferimento a pagina
      final destPatterns = [
        RegExp(r'/Dest\s*\[.*?/Page\s*(\d+)', dotAll: true),
        RegExp(r'/D\s*\[.*?/Page\s*(\d+)', dotAll: true),
        RegExp(r'/Dest\s+(\d+)\s+\d+\s+R'),
      ];

      for (final pattern in destPatterns) {
        final match = pattern.firstMatch(objContent);
        if (match != null) {
          return int.tryParse(match.group(1) ?? '1') ?? 1;
        }
      }

      return 1;
    } catch (_) {
      return 1;
    }
  }

// Determina livello del bookmark dalla posizione
  int _determineBookmarkLevel(String pdfText, int position) {
    try {
      // Conta quanti oggetti "Outline" ci sono prima di questa posizione
      final outlinePattern = RegExp(r'/Type\s*/Outlines');
      final outlinesBefore = outlinePattern.allMatches(pdfText.substring(0, position)).length;
      return outlinesBefore + 1;
    } catch (_) {
      return 1;
    }
  }

// Trova pagina ESATTA per un bookmark
  int _findExactPageForBookmark(String pdfText, int start, int end) {
    try {
      // Estrai un contesto più ampio attorno al bookmark
      final contextStart = start - 500 > 0 ? start - 500 : 0;
      final contextEnd = end + 500 < pdfText.length ? end + 500 : pdfText.length;
      final context = pdfText.substring(contextStart, contextEnd);

      // Cerca riferimenti a pagina nel contesto
      final pagePatterns = [
        RegExp(r'/Page\s*(\d+)'),
        RegExp(r'/P\s*(\d+)'),
        RegExp(r'\[.*?/Page\s*(\d+)', dotAll: true),
      ];

      for (final pattern in pagePatterns) {
        final matches = pattern.allMatches(context);
        for (final match in matches) {
          final pageNum = int.tryParse(match.group(1) ?? '');
          if (pageNum != null && pageNum > 0 && pageNum < 10000) {
            return pageNum;
          }
        }
      }

      // Fallback: conta oggetti Page
      final pageObjPattern = RegExp(r'/Type\s*/Page');
      final pagesBefore = pageObjPattern.allMatches(pdfText.substring(0, start)).length;
      return pagesBefore + 1;

    } catch (_) {
      return 1;
    }
  }
  // APPROCCIO 1: Cerca segnalibri nella struttura PDF


  // Estrai titoli dall'oggetto Outlines
  void _extractTitlesFromOutlineObject(String outlineContent, List<Map<String, dynamic>> sections) {
    try {
      // Pattern per titoli nell'outline
      final titlePatterns = [
        RegExp(r'/Title\s*\(([^)]+)\)'),
        RegExp(r'/(?:T|t)itle\s*:?\s*([^\s/]+)', caseSensitive: false),
      ];

      int itemCount = 0;
      for (final pattern in titlePatterns) {
        final matches = pattern.allMatches(outlineContent);
        for (final match in matches) {
          final title = match.group(1);
          if (title != null && title.isNotEmpty && title.length > 1) {
            itemCount++;
            final cleanedTitle = _cleanPdfText(title);

            sections.add({
              'titolo': cleanedTitle,
              'pagina': (itemCount % 10) + 1, // Stima approssimativa
              'livello': itemCount == 1 ? 1 : 2,
              'tipo': 'outline_item',
              'fonte': 'oggetto_outline',
            });

            if (itemCount <= 3) {
              debugPrint('   📝 Titolo nell\'outline: "$cleanedTitle"');
            }
          }
        }
      }

      if (itemCount > 0) {
        debugPrint('   ✅ Trovati $itemCount titoli nell\'oggetto Outlines');
      }

    } catch (e) {
      debugPrint('   ⚠️ Errore estrazione titoli outline: $e');
    }
  }

  // APPROCCIO 2: Cerca nel testo del PDF
  Future<List<Map<String, dynamic>>> _searchInPdfText(File pdfFile) async {
    final List<Map<String, dynamic>> sections = [];

    try {
      final bytes = await pdfFile.readAsBytes();
      final pdfText = latin1.decode(bytes, allowInvalid: true);

      debugPrint('   📄 Analisi testo PDF (${pdfText.length} caratteri)');

      // Pattern per identificare potenziali titoli
      final patterns = [
        RegExp(r'([A-Z][A-Za-z\s,.\-]{10,80}[a-zA-Z.])'), // Testo che sembra un titolo
        RegExp(r'\d+[\.\)]\s+([A-Z][A-Za-z\s]{10,50})'), // Numerazione tipo "1. Titolo"
        RegExp(r'[IVXLCDM]+[\.\)]\s+([A-Z][A-Za-z\s]{10,50})'), // Numeri romani
      ];

      int lineNum = 0;
      final lines = pdfText.split('\n');

      for (final line in lines) {
        lineNum++;
        final trimmed = line.trim();

        if (trimmed.length < 10 || trimmed.length > 200) continue;

        // Salta linee tecniche
        if (trimmed.contains('/Type') || trimmed.contains('/Filter')) continue;
        if (trimmed.contains('stream') || trimmed.contains('endstream')) continue;
        if (trimmed.contains('obj') || trimmed.contains('endobj')) continue;

        for (final pattern in patterns) {
          final match = pattern.firstMatch(trimmed);
          if (match != null && match.groupCount >= 1) {
            final title = match.group(1)?.trim() ?? '';

            if (title.length >= 5 && _isValidBookmarkTitle(title)) {
              // Stima pagina: circa 50 righe per pagina
              final pageNum = (lineNum ~/ 50) + 1;

              sections.add({
                'titolo': title,
                'pagina': pageNum,
                'livello': 2,
                'tipo': 'text_found',
                'fonte': 'pdf_text',
              });

              break;
            }
          }
        }
      }

      debugPrint('   ✅ Trovati ${sections.length} potenziali titoli nel testo');
      return sections;

    } catch (e) {
      debugPrint('   ⚠️ Errore analisi testo: $e');
      return [];
    }
  }

  // APPROCCIO 3: Genera struttura base
  List<Map<String, dynamic>> _generateFallbackStructure(File pdfFile) {
    final List<Map<String, dynamic>> sections = [];

    try {
      final fileName = p.basenameWithoutExtension(pdfFile.path);
      final fileSize = pdfFile.lengthSync();

      // Stima pagine: ~50KB per pagina
      final estimatedPages = (fileSize / 50000).ceil().clamp(1, 100);

      debugPrint('   📊 Dimensione file: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');
      debugPrint('   📄 Pagine stimate: $estimatedPages');

      // Titolo principale
      sections.add({
        'titolo': fileName,
        'pagina': 1,
        'livello': 1,
        'tipo': 'generated',
        'fonte': 'metadati',
      });

      // Pagine numerate
      for (int i = 1; i <= estimatedPages && i <= 20; i++) {
        sections.add({
          'titolo': 'Pagina $i',
          'pagina': i,
          'livello': 2,
          'tipo': 'generated',
          'fonte': 'stima_pagine',
        });
      }

      if (estimatedPages > 20) {
        sections.add({
          'titolo': '... continua fino a pagina $estimatedPages',
          'pagina': estimatedPages,
          'livello': 2,
          'tipo': 'generated',
          'fonte': 'stima_pagine',
        });
      }

      return sections;

    } catch (e) {
      debugPrint('   ⚠️ Errore generazione struttura: $e');
      return [];
    }
  }

  // METODI DI SUPPORTO

  // Pulisci testo PDF
  String _cleanPdfText(String text) {
    try {
      String cleaned = text;

      // Decodifica codici ottali
      cleaned = cleaned.replaceAllMapped(RegExp(r'\\(\d{3})'), (match) {
        try {
          final code = int.parse(match.group(1)!);
          return String.fromCharCode(code);
        } catch (_) {
          return ' ';
        }
      });

      // Rimuovi caratteri di controllo
      cleaned = cleaned.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ');

      // Rimuovi \r\n finali
      cleaned = cleaned.replaceAll(RegExp(r'[\r\n]+$'), '');

      // Normalizza spazi
      cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();

      return cleaned;
    } catch (_) {
      return text.replaceAll(RegExp(r'\s+'), ' ').trim();
    }
  }

  // Stima pagina dal contesto
  int _estimatePageFromContext(String pdfText, int position) {
    try {
      // Conta oggetti "Page" prima della posizione
      final pagePattern = RegExp(r'/Type\s*/Page', caseSensitive: false);
      final pagesBefore = pagePattern.allMatches(pdfText.substring(0, position)).length;
      return pagesBefore + 1;
    } catch (_) {
      return 1;
    }
  }
  // ================= CALCOLO PAGINE MIGLIORATO =================
  int _estimatePageFromPosition(String pdfText, int position) {
    try {
      // Cerca TUTTI i riferimenti a pagine
      final pagePatterns = [
        RegExp(r'/Type\s*/Page'),
        RegExp(r'/Page\s+(\d+)\s+\d+\s+R'),
        RegExp(r'/P\s+(\d+)\s+\d+\s+R'),
        RegExp(r'/Kids\s*\[.*?(\d+\s+\d+\s+R)', dotAll: true),
      ];

      final List<int> pagePositions = [];

      for (final pattern in pagePatterns) {
        final matches = pattern.allMatches(pdfText);
        for (final match in matches) {
          pagePositions.add(match.start);
        }
      }

      // Ordina le posizioni
      pagePositions.sort();

      if (pagePositions.isEmpty) {
        // Stima in base alla dimensione del file (90 pagine totali)
        final totalLength = pdfText.length;
        final percentage = position / totalLength;
        return (percentage * 90).ceil().clamp(1, 90);
      }

      // Trova la pagina più vicina
      int closestPage = 1;
      int minDistance = 1000000;

      for (int i = 0; i < pagePositions.length; i++) {
        final pagePos = pagePositions[i];
        final distance = (pagePos - position).abs();

        if (distance < minDistance) {
          minDistance = distance;
          closestPage = i + 1;
        }
      }

      // Limita al numero massimo di pagine del PDF (90)
      return closestPage.clamp(1, 90);

    } catch (_) {
      return 1;
    }
  }

  // Verifica se è un titolo valido
  bool _isValidTitle(String text) {
    if (text.length < 5 || text.length > 100) return false;

    // Deve contenere lettere ASCII
    if (!RegExp(r'[A-Za-z]').hasMatch(text)) return false;

    // Non deve contenere caratteri di controllo o binari
    if (RegExp(r'[\x00-\x1F\x7F-\xFF]').hasMatch(text)) return false;

    // Deve contenere almeno una vocale
    if (!RegExp(r'[aeiouAEIOU]').hasMatch(text)) return false;

    // Non deve essere tutto numeri
    if (RegExp(r'^\d+$').hasMatch(text)) return false;

    // Non deve essere dati tecnici PDF
    if (text.contains('/') && text.contains('R')) return false;

    // Non deve essere tutto caratteri speciali
    final letterCount = RegExp(r'[A-Za-z]').allMatches(text).length;
    if (letterCount < text.length / 2) return false; // Almeno metà lettere

    return true;
  }

  // Determina livello del titolo
  int _determineTitleLevel(String title) {
    if (RegExp(r'^\d+\.\d+\.\d+').hasMatch(title)) return 3;
    if (RegExp(r'^\d+\.\d+').hasMatch(title)) return 2;
    if (RegExp(r'^[IVXLCDM]+[\.\)]').hasMatch(title)) return 1;
    if (title.toUpperCase() == title && title.length < 50) return 1;
    return 2;
  }

  // Ordina e pulisci le sezioni
  List<Map<String, dynamic>> _sortAndCleanSections(List<Map<String, dynamic>> sections) {
    final cleaned = <Map<String, dynamic>>[];
    final seenTitles = <String>{};

    for (final section in sections) {
      String title = section['titolo']?.toString().trim() ?? '';
      final page = section['pagina'] as int? ?? 1;

      if (title.isEmpty || title.length < 2) continue;

      // Pulisci ulteriormente il titolo
      title = _cleanPdfText(title);

      // Crea una chiave unica
      final key = '${title.toLowerCase().substring(0, min(title.length, 30))}_$page';

      if (!seenTitles.contains(key)) {
        seenTitles.add(key);

        final cleanSection = Map<String, dynamic>.from(section);
        cleanSection['titolo'] = title;
        cleanSection['pagina'] = page;

        cleaned.add(cleanSection);
      }
    }

    // Ordina per pagina, poi per titolo
    cleaned.sort((a, b) {
      final pageA = a['pagina'] as int;
      final pageB = b['pagina'] as int;

      if (pageA != pageB) return pageA.compareTo(pageB);

      final titleA = a['titolo'] as String;
      final titleB = b['titolo'] as String;
      return titleA.compareTo(titleB);
    });

    debugPrint('   📊 Sezioni finali pulite: ${cleaned.length}');

    // Debug: mostra la distribuzione delle pagine
    final pageDistribution = <int, int>{};
    for (final section in cleaned) {
      final page = section['pagina'] as int;
      pageDistribution[page] = (pageDistribution[page] ?? 0) + 1;
    }

    if (pageDistribution.length > 1) {
      debugPrint('   📈 Distribuzione pagine:');
      final sortedPages = pageDistribution.keys.toList()..sort();
      for (final page in sortedPages) {
        debugPrint('      Pagina $page: ${pageDistribution[page]} segnalibri');
      }
    }

    return cleaned;
  }

  int min(int a, int b) => a < b ? a : b;

  // Outline di fallback
  List<Map<String, dynamic>> _generateFallbackOutline(File pdfFile) {
    final fileName = p.basenameWithoutExtension(pdfFile.path);

    return [
      {
        'titolo': '📄 $fileName',
        'pagina': 1,
        'livello': 1,
        'tipo': 'fallback',
        'fonte': 'sistema',
      },
      {
        'titolo': '⚠️ PDF senza struttura outline',
        'pagina': 1,
        'livello': 2,
        'tipo': 'fallback',
        'fonte': 'sistema',
      },
      {
        'titolo': '💡 Il PDF potrebbe non avere segnalibri',
        'pagina': 1,
        'livello': 3,
        'tipo': 'fallback',
        'fonte': 'sistema',
      },
    ];
  }

  // Metodo di analisi completo (per compatibilità)
  Future<Map<String, dynamic>> analyzeAndExport(File pdfFile) async {
    debugPrint('🔍 ANALISI COMPLETA PDF: ${pdfFile.path}');
    final startTime = DateTime.now();

    try {
      final sections = await extractRealOutlineFromPdf(pdfFile);

      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      // Prepara dati CSV
      final csvData = <List<dynamic>>[];
      csvData.add(['Titolo', 'Pagina', 'Livello', 'Tipo', 'Fonte', 'Data Estrazione']);

      for (final section in sections) {
        csvData.add([
          section['titolo'],
          section['pagina'],
          section['livello'],
          section['tipo'] ?? 'sconosciuto',
          section['fonte'] ?? 'sconosciuta',
          DateTime.now().toIso8601String(),
        ]);
      }

      return {
        'successo': true,
        'file': pdfFile.path,
        'nome_file': p.basename(pdfFile.path),
        'sezioni_trovate': sections.length,
        'sezioni': sections,
        'csv_data': csvData,
        'tempo_elaborazione': '${duration.inSeconds}.${duration.inMilliseconds % 1000}s',
        'data_analisi': DateTime.now().toIso8601String(),
      };

    } catch (e) {
      return {
        'successo': false,
        'errore': e.toString(),
        'file': pdfFile.path,
        'data_analisi': DateTime.now().toIso8601String(),
      };
    }
  }
// METODO PER ANALIZZARE PAGINE NEL PDF
  Future<void> _analyzePdfPages(File pdfFile) async {
    try {
      final bytes = await pdfFile.readAsBytes();
      String pdfText;

      try {
        pdfText = utf8.decode(bytes, allowMalformed: true);
      } catch (_) {
        pdfText = latin1.decode(bytes, allowInvalid: true);
      }

      // Pattern per oggetti Page
      final pageObjPattern = RegExp(r'/(?:Page|P)\s+(\d+)\s+\d+\s+R');
      final pageMatches = pageObjPattern.allMatches(pdfText);

      debugPrint('   📄 Analisi oggetti Page nel PDF:');
      debugPrint('      Trovati ${pageMatches.length} oggetti Page');

      int count = 0;
      for (final match in pageMatches.take(10)) {
        count++;
        debugPrint('      $count. Posizione: ${match.start}, Oggetto: ${match.group(0)}');
      }

      if (pageMatches.length > 10) {
        debugPrint('      ... e altri ${pageMatches.length - 10} oggetti');
      }

    } catch (e) {
      debugPrint('   ⚠️ Errore analisi pagine: $e');
    }
  }

// METODO PER CALCOLARE PAGINE DA POSIZIONE
  int _calculatePageFromPosition(String pdfText, int position) {
    try {
      // Cerca tutti gli oggetti Page
      final pagePattern = RegExp(r'/(?:Page|P)\s+\d+\s+\d+\s+R');
      final allPageMatches = pagePattern.allMatches(pdfText).toList();

      if (allPageMatches.isEmpty) return 1;

      // Trova quale oggetto Page viene prima della posizione
      int pageCount = 0;
      for (final match in allPageMatches) {
        if (match.start < position) {
          pageCount++;
        } else {
          break;
        }
      }

      return pageCount.clamp(1, allPageMatches.length);
    } catch (_) {
      return 1;
    }
  }
  // Genera HTML (per compatibilità)

  String generateHtmlOutline(List<Map<String, dynamic>> sections) {
    final buffer = StringBuffer();
    buffer.writeln('<!DOCTYPE html>');
    buffer.writeln('<html><head><meta charset="UTF-8"><title>Sommario PDF</title>');
    buffer.writeln('<style>');
    buffer.writeln('body { font-family: Arial, sans-serif; margin: 20px; }');
    buffer.writeln('.section { margin: 5px 0; }');
    buffer.writeln('.level1 { font-weight: bold; font-size: 16px; }');
    buffer.writeln('.level2 { font-weight: bold; font-size: 14px; margin-left: 20px; }');
    buffer.writeln('.level3 { font-size: 13px; margin-left: 40px; }');
    buffer.writeln('.page { color: #666; font-size: 12px; margin-left: 10px; }');
    buffer.writeln('</style>');
    buffer.writeln('</head><body>');
    buffer.writeln('<h1>📋 Sommario PDF</h1>');

    for (final section in sections) {
      final level = section['livello'] as int;
      final className = 'level$level';

      buffer.writeln('<div class="section $className">');
      buffer.writeln('<span>${section['titolo']}</span>');
      buffer.writeln('<span class="page">- Pagina ${section['pagina']}</span>');
      buffer.writeln('</div>');
    }

    buffer.writeln('</body></html>');
    return buffer.toString();
  }

  // Salva risultati CSV
  Future<File> saveCsvResults({
    required List<Map<String, dynamic>> sections,
    required File pdfFile,
    String outputPath = '',
  }) async {
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final dateStr = DateTime.now().toString().split(' ').first.replaceAll('-', '');

      final outputDir = outputPath.isNotEmpty
          ? outputPath
          : Directory.current.path;

      final fileName = p.basenameWithoutExtension(pdfFile.path);
      final csvFile = File('$outputDir/${fileName}_outline_$dateStr.csv');

      final csvContent = StringBuffer();

      // Intestazione
      csvContent.writeln('Titolo,Pagina,Livello,Tipo,Fonte,DataEstrazione');

      // Dati
      for (final section in sections) {
        csvContent.writeln([
          '"${section['titolo']?.toString().replaceAll('"', '""') ?? ''}"',
          section['pagina']?.toString() ?? '1',
          section['livello']?.toString() ?? '1',
          '"${section['tipo']?.toString().replaceAll('"', '""') ?? ''}"',
          '"${section['fonte']?.toString().replaceAll('"', '""') ?? ''}"',
          DateTime.now().toIso8601String(),
        ].join(','));
      }

      await csvFile.writeAsString(csvContent.toString());
      debugPrint('💾 CSV salvato: ${csvFile.path} (${sections.length} record)');

      return csvFile;

    } catch (e) {
      debugPrint('❌ Errore salvataggio CSV: $e');
      rethrow;
    }
  }
}