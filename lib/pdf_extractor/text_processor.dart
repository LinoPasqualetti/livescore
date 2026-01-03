// lib/pdf_extractor/// lib/pdf_extractor/text_processor.dart
// class TextProcessor {
//   ProcessedText processPageText(String rawText) {
//     final lines = rawText.split('\n');
//     final List<String> paragraphs = [];
//     final List<String> cleanedLines = [];
//
//     String currentParagraph = '';
//
//     for (final line in lines) {
//       final cleanedLine = _cleanTextLine(line);
//
//       if (cleanedLine.isNotEmpty) {
//         cleanedLines.add(cleanedLine);
//
//         // Determina se è fine paragrafo
//         if (_isEndOfParagraph(cleanedLine)) {
//           if (currentParagraph.isNotEmpty) {
//             paragraphs.add(currentParagraph.trim());
//             currentParagraph = '';
//           }
//         } else {
//           if (currentParagraph.isNotEmpty) {
//             currentParagraph += ' ';
//           }
//           currentParagraph += cleanedLine;
//         }
//       }
//     }
//
//     // Aggiungi l'ultimo paragrafo
//     if (currentParagraph.isNotEmpty) {
//       paragraphs.add(currentParagraph.trim());
//     }
//
//     // Identifica sezioni
//     final sections = _identifySections(paragraphs);
//
//     return ProcessedText(
//       rawText: rawText,
//       cleanedLines: cleanedLines,
//       paragraphs: paragraphs,
//       sections: sections,
//     );
//   }
//
//   String _cleanTextLine(String line) {
//     // Rimuovi spazi extra
//     String cleaned = line.trim();
//
//     // Rimuovi caratteri di controllo
//     cleaned = cleaned.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');
//
//     // Normalizza spazi
//     cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ');
//
//     // Correggi encoding comune
//     cleaned = cleaned
//         .replaceAll('Ã¨', 'è')
//         .replaceAll('Ã©', 'é')
//         .replaceAll('Ã', 'à')
//         .replaceAll('Ã¬', 'ì')
//         .replaceAll('Ã²', 'ò')
//         .replaceAll('Ã¹', 'ù')
//         .replaceAll('Ã§', 'ç')
//         .replaceAll('Â', '')
//         .replaceAll('â€™', '\'')
//         .replaceAll('â€œ', '"')
//         .replaceAll('â€', '"');
//
//     return cleaned;
//   }
//
//   bool _isEndOfParagraph(String line) {
//     // Fine paragrafo se:
//     // 1. Termina con punto, punto esclamativo o interrogativo
//     if (line.endsWith('.') ||
//         line.endsWith('!') ||
//         line.endsWith('
class TextProcessor {
  ProcessedText processPageText(String rawText) {
    final lines = rawText.split('\n');
    final List<String> paragraphs = [];
    final List<String> cleanedLines = [];

    String currentParagraph = '';

    for (final line in lines) {
      final cleanedLine = _cleanTextLine(line);

      if (cleanedLine.isNotEmpty) {
        cleanedLines.add(cleanedLine);

        // Determina se è fine paragrafo
        if (_isEndOfParagraph(cleanedLine)) {
          if (currentParagraph.isNotEmpty) {
            paragraphs.add(currentParagraph.trim());
            currentParagraph = '';
          }
        } else {
          if (currentParagraph.isNotEmpty) {
            currentParagraph += ' ';
          }
          currentParagraph += cleanedLine;
        }
      }
    }

    // Aggiungi l'ultimo paragrafo
    if (currentParagraph.isNotEmpty) {
      paragraphs.add(currentParagraph.trim());
    }

    // Identifica sezioni
    final sections = _identifySections(paragraphs);

    return ProcessedText(
      rawText: rawText,
      cleanedLines: cleanedLines,
      paragraphs: paragraphs,
      sections: sections,
    );
  }

  String _cleanTextLine(String line) {
    // Rimuovi spazi extra
    String cleaned = line.trim();

    // Rimuovi caratteri di controllo
    cleaned = cleaned.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');

    // Normalizza spazi
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ');

    // Correggi encoding comune
    cleaned = cleaned
        .replaceAll('Ã¨', 'è')
        .replaceAll('Ã©', 'é')
        .replaceAll('Ã', 'à')
        .replaceAll('Ã¬', 'ì')
        .replaceAll('Ã²', 'ò')
        .replaceAll('Ã¹', 'ù')
        .replaceAll('Ã§', 'ç')
        .replaceAll('Â', '')
        .replaceAll('â€™', '\'')
        .replaceAll('â€œ', '"')
        .replaceAll('â€', '"');

    return cleaned;
  }

  bool _isEndOfParagraph(String line) {
    // Fine paragrafo se:
    // 1. Termina con punto, punto esclamativo o interrogativo
    if (line.endsWith('.') ||
        line.endsWith('!') ||
        line.endsWith('