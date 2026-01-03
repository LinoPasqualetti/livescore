// lib/pdf_extractor/models/pdf_page.dart
class PdfPage {
  final int pageNumber;
  final String rawText;
  final List<PdfTable> tables;
  final List<String> paragraphs;
  final Size pageSize;

  PdfPage({
    required this.pageNumber,
    required this.rawText,
    required this.tables,
    required this.paragraphs,
    required this.pageSize,
  });
}

// lib/pdf_extractor/models/pdf_table.dart
class PdfTable {
  final int pageNumber;
  final Rect bounds;
  final List<List<String>> rows;
  final List<String> headers;
  final TableType type;

  PdfTable({
    required this.pageNumber,
    required this.bounds,
    required this.rows,
    required this.headers,
    this.type = TableType.UNKNOWN,
  });

  int get columnCount => headers.length;
  int get rowCount => rows.length;
}

enum TableType {
  UNKNOWN,
  CATALOG,
  INVENTORY,
  PRICE_LIST,
  CONTACT_LIST,
  SCHEDULE
}

// lib/pdf_extractor/models/extraction_result.dart
class ExtractionResult {
  final String pdfPath;
  final DateTime extractionDate;
  final List<PdfPage> pages;
  final List<PdfTable> allTables;
  final List<String> allText;
  final ExtractionStats stats;
  final String? csvOutputPath;

  ExtractionResult({
    required this.pdfPath,
    required this.extractionDate,
    required this.pages,
    required this.allTables,
    required this.allText,
    required this.stats,
    this.csvOutputPath,
  });
}

class ExtractionStats {
  final int totalPages;
  final int tablesFound;
  final int rowsExtracted;
  final int columnsFound;
  final Duration extractionTime;
  final List<String> warnings;
  final List<String> errors;

  ExtractionStats({
    required this.totalPages,
    required this.tablesFound,
    required this.rowsExtracted,
    required this.columnsFound,
    required this.extractionTime,
    this.warnings = const [],
    this.errors = const [],
  });
}