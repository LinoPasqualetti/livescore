// lib/pdf_extractor/table_detector.dart
import 'dart:math';
import 'package:pdf_text/pdf_text.dart';

class TableRegion {
  final int pageNumber;
  final Rectangle<double> boundingBox;
  final List<TableCell> cells;
  final double confidence;

  TableRegion({
    required this.pageNumber,
    required this.boundingBox,
    required this.cells,
    this.confidence = 1.0,
  });

  Map<String, dynamic> toJson() {
    return {
      'page': pageNumber,
      'x': boundingBox.left,
      'y': boundingBox.top,
      'width': boundingBox.width,
      'height': boundingBox.height,
      'confidence': confidence,
      'cell_count': cells.length,
    };
  }
}

class TableCell {
  final Rectangle<double> boundingBox;
  final String text;
  final int row;
  final int column;
  final int rowSpan;
  final int colSpan;

  TableCell({
    required this.boundingBox,
    required this.text,
    required this.row,
    required this.column,
    this.rowSpan = 1,
    this.colSpan = 1,
  });
}

class TableDetectionConfig {
  final double minCellWidth;
  final double minCellHeight;
  final double maxGapX;
  final double maxGapY;
  final double minRows;
  final double minCols;
  final double minTableWidth;
  final double minTableHeight;
  final double textDensityThreshold;

  TableDetectionConfig({
    this.minCellWidth = 20.0,
    this.minCellHeight = 10.0,
    this.maxGapX = 30.0,
    this.maxGapY = 15.0,
    this.minRows = 2,
    this.minCols = 2,
    this.minTableWidth = 100.0,
    this.minTableHeight = 50.0,
    this.textDensityThreshold = 0.3,
  });
}

class TableDetector {
  final TableDetectionConfig config;

  TableDetector({TableDetectionConfig? config})
      : config = config ?? TableDetectionConfig();

  List<TableRegion> detectTables(List<PdfPage> pages) {
    final List<TableRegion> tables = [];

    for (int pageIndex = 0; pageIndex < pages.length; pageIndex++) {
      final page = pages[pageIndex];
      final pageTables = _detectTablesInPage(page, pageIndex + 1);
      tables.addAll(pageTables);
    }

    return tables;
  }

  List<TableRegion> _detectTablesInPage(PdfPage page, int pageNumber) {
    final List<TableRegion> tables = [];

    // Ottieni tutti i blocchi di testo dalla pagina
    final textBoxes = page.textBoxes;
    if (textBoxes.isEmpty) return tables;

    // Raggruppa i blocchi di testo in potenziali celle
    final potentialCells = _groupTextIntoPotentialCells(textBoxes);

    // Trova righe e colonne
    final rows = _groupCellsIntoRows(potentialCells);
    final columns = _groupCellsIntoColumns(potentialCells);

    // Identifica strutture tabellari
    final tableStructures = _identifyTableStructures(rows, columns);

    for (final structure in tableStructures) {
      final table = _createTableRegion(structure, pageNumber);
      if (table != null) {
        tables.add(table);
      }
    }

    return tables;
  }

  List<TableCell> _groupTextIntoPotentialCells(List<PdfTextBox> textBoxes) {
    final List<TableCell> cells = [];

    // Prima passata: crea celle base dai textBoxes
    for (final textBox in textBoxes) {
      final cell = TableCell(
        boundingBox: Rectangle(
          textBox.left,
          textBox.top,
          textBox.width,
          textBox.height,
        ),
        text: textBox.text.trim(),
        row: -1, // Sarà determinato dopo
        column: -1,
      );
      cells.add(cell);
    }

    // Raggruppa celle vicine orizzontalmente
    final mergedCells = _mergeHorizontalCells(cells);

    // Raggruppa celle vicine verticalmente
    return _mergeVerticalCells(mergedCells);
  }

  List<TableCell> _mergeHorizontalCells(List<TableCell> cells) {
    if (cells.isEmpty) return [];

    // Ordina per coordinata X
    cells.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));

    final List<TableCell> merged = [];
    TableCell? current = cells.first;

    for (int i = 1; i < cells.length; i++) {
      final next = cells[i];

      // Verifica se le celle sono vicine orizzontalmente
      final gap = next.boundingBox.left - current!.boundingBox.right;
      final verticalOverlap = _calculateVerticalOverlap(
        current.boundingBox,
        next.boundingBox,
      );

      if (gap.abs() < config.maxGapX && verticalOverlap > 0.5) {
        // Unisci le celle
        final newLeft = min(current.boundingBox.left, next.boundingBox.left);
        final newTop = min(current.boundingBox.top, next.boundingBox.top);
        final newRight = max(current.boundingBox.right, next.boundingBox.right);
        final newBottom = max(current.boundingBox.bottom, next.boundingBox.bottom);

        current = TableCell(
          boundingBox: Rectangle(
            newLeft,
            newTop,
            newRight - newLeft,
            newBottom - newTop,
          ),
          text: '${current.text} ${next.text}',
          row: -1,
          column: -1,
        );
      } else {
        merged.add(current);
        current = next;
      }
    }

    if (current != null) {
      merged.add(current);
    }

    return merged;
  }

  List<TableCell> _mergeVerticalCells(List<TableCell> cells) {
    if (cells.isEmpty) return [];

    // Ordina per coordinata Y
    cells.sort((a, b) => a.boundingBox.top.compareTo(b.boundingBox.top));

    final List<TableCell> merged = [];
    TableCell? current = cells.first;

    for (int i = 1; i < cells.length; i++) {
      final next = cells[i];

      // Verifica se le celle sono vicine verticalmente
      final gap = next.boundingBox.top - current!.boundingBox.bottom;
      final horizontalOverlap = _calculateHorizontalOverlap(
        current.boundingBox,
        next.boundingBox,
      );

      if (gap.abs() < config.maxGapY && horizontalOverlap > 0.5) {
        // Unisci le celle
        final newLeft = min(current.boundingBox.left, next.boundingBox.left);
        final newTop = min(current.boundingBox.top, next.boundingBox.top);
        final newRight = max(current.boundingBox.right, next.boundingBox.right);
        final newBottom = max(current.boundingBox.bottom, next.boundingBox.bottom);

        current = TableCell(
          boundingBox: Rectangle(
            newLeft,
            newTop,
            newRight - newLeft,
            newBottom - newTop,
          ),
          text: '${current.text}\n${next.text}',
          row: -1,
          column: -1,
        );
      } else {
        merged.add(current);
        current = next;
      }
    }

    if (current != null) {
      merged.add(current);
    }

    return merged;
  }

  List<List<TableCell>> _groupCellsIntoRows(List<TableCell> cells) {
    if (cells.isEmpty) return [];

    // Ordina per coordinata Y
    cells.sort((a, b) => a.boundingBox.top.compareTo(b.boundingBox.top));

    final List<List<TableCell>> rows = [];
    List<TableCell> currentRow = [cells.first];

    for (int i = 1; i < cells.length; i++) {
      final cell = cells[i];
      final lastCell = currentRow.last;

      // Verifica se la cella è nella stessa riga
      final verticalDistance = (cell.boundingBox.center.y - lastCell.boundingBox.center.y).abs();
      final avgHeight = (cell.boundingBox.height + lastCell.boundingBox.height) / 2;

      if (verticalDistance < avgHeight * 0.5) {
        currentRow.add(cell);
      } else {
        rows.add(List.from(currentRow));
        currentRow = [cell];
      }
    }

    if (currentRow.isNotEmpty) {
      rows.add(currentRow);
    }

    // Ordina ogni riga per coordinata X
    for (final row in rows) {
      row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
    }

    return rows;
  }

  List<List<TableCell>> _groupCellsIntoColumns(List<TableCell> cells) {
    if (cells.isEmpty) return [];

    // Ordina per coordinata X
    cells.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));

    final List<List<TableCell>> columns = [];
    List<TableCell> currentColumn = [cells.first];

    for (int i = 1; i < cells.length; i++) {
      final cell = cells[i];
      final lastCell = currentColumn.last;

      // Verifica se la cella è nella stessa colonna
      final horizontalDistance = (cell.boundingBox.center.x - lastCell.boundingBox.center.x).abs();
      final avgWidth = (cell.boundingBox.width + lastCell.boundingBox.width) / 2;

      if (horizontalDistance < avgWidth * 0.5) {
        currentColumn.add(cell);
      } else {
        columns.add(List.from(currentColumn));
        currentColumn = [cell];
      }
    }

    if (currentColumn.isNotEmpty) {
      columns.add(currentColumn);
    }

    // Ordina ogni colonna per coordinata Y
    for (final column in columns) {
      column.sort((a, b) => a.boundingBox.top.compareTo(b.boundingBox.top));
    }

    return columns;
  }

  List<TableStructure> _identifyTableStructures(
      List<List<TableCell>> rows,
      List<List<TableCell>> columns,
      ) {
    final List<TableStructure> structures = [];

    // Cerca pattern rettangolari
    for (int startRow = 0; startRow < rows.length; startRow++) {
      for (int endRow = startRow + 1; endRow < rows.length; endRow++) {
        for (int startCol = 0; startCol < columns.length; startCol++) {
          for (int endCol = startCol + 1; endCol < columns.length; endCol++) {
            final cellsInRegion = _getCellsInRegion(
              rows,
              startRow,
              endRow,
              startCol,
              endCol,
            );

            if (_isValidTableStructure(cellsInRegion)) {
              structures.add(TableStructure(
                rows: rows.sublist(startRow, endRow + 1),
                columns: columns.sublist(startCol, endCol + 1),
                startRow: startRow,
                endRow: endRow,
                startCol: startCol,
                endCol: endCol,
              ));
            }
          }
        }
      }
    }

    return structures;
  }

  List<TableCell> _getCellsInRegion(
      List<List<TableCell>> rows,
      int startRow,
      int endRow,
      int startCol,
      int endCol,
      ) {
    final List<TableCell> cells = [];

    for (int r = startRow; r <= endRow; r++) {
      for (int c = startCol; c <= endCol; c++) {
        if (r < rows.length && c < rows[r].length) {
          cells.add(rows[r][c]);
        }
      }
    }

    return cells;
  }

  bool _isValidTableStructure(List<TableCell> cells) {
    if (cells.length < config.minRows * config.minCols) return false;

    // Calcola bounding box complessivo
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final cell in cells) {
      final rect = cell.boundingBox;
      minX = min(minX, rect.left);
      minY = min(minY, rect.top);
      maxX = max(maxX, rect.right);
      maxY = max(maxY, rect.bottom);
    }

    final width = maxX - minX;
    final height = maxY - minY;

    if (width < config.minTableWidth || height < config.minTableHeight) {
      return false;
    }

    // Calcola densità del testo nell'area
    final textArea = cells.fold<double>(0, (sum, cell) => sum + cell.boundingBox.area);
    final tableArea = width * height;
    final textDensity = textArea / tableArea;

    return textDensity >= config.textDensityThreshold;
  }

  TableRegion? _createTableRegion(TableStructure structure, int pageNumber) {
    // Calcola bounding box della tabella
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final row in structure.rows) {
      for (final cell in row) {
        final rect = cell.boundingBox;
        minX = min(minX, rect.left);
        minY = min(minY, rect.top);
        maxX = max(maxX, rect.right);
        maxY = max(maxY, rect.bottom);
      }
    }

    final boundingBox = Rectangle(
      minX,
      minY,
      maxX - minX,
      maxY - minY,
    );

    // Assegna coordinate di riga/colonna alle celle
    final List<TableCell> structuredCells = [];
    for (int r = 0; r < structure.rows.length; r++) {
      final row = structure.rows[r];
      for (int c = 0; c < row.length; c++) {
        final cell = row[c];
        final structuredCell = TableCell(
          boundingBox: cell.boundingBox,
          text: cell.text,
          row: r,
          column: c,
        );
        structuredCells.add(structuredCell);
      }
    }

    return TableRegion(
      pageNumber: pageNumber,
      boundingBox: boundingBox,
      cells: structuredCells,
      confidence: _calculateConfidence(structure),
    );
  }

  double _calculateConfidence(TableStructure structure) {
    double confidence = 1.0;

    // Penalizza righe/colonne con celle mancanti
    final rowCompleteness = structure.rows.fold<double>(0, (sum, row) {
      return sum + (row.length / structure.columns.length);
    }) / structure.rows.length;

    final colCompleteness = structure.columns.fold<double>(0, (sum, col) {
      return sum + (col.length / structure.rows.length);
    }) / structure.columns.length;

    confidence *= (rowCompleteness + colCompleteness) / 2;

    // Penalizza celle troppo piccole
    final avgCellWidth = structure.rows.expand((row) => row)
        .fold<double>(0, (sum, cell) => sum + cell.boundingBox.width) /
        (structure.rows.length * structure.columns.length);

    final avgCellHeight = structure.rows.expand((row) => row)
        .fold<double>(0, (sum, cell) => sum + cell.boundingBox.height) /
        (structure.rows.length * structure.columns.length);

    if (avgCellWidth < config.minCellWidth || avgCellHeight < config.minCellHeight) {
      confidence *= 0.7;
    }

    return confidence.clamp(0.0, 1.0);
  }

  double _calculateVerticalOverlap(Rectangle<double> a, Rectangle<double> b) {
    final overlapY = max(0, min(a.bottom, b.bottom) - max(a.top, b.top));
    final minHeight = min(a.height, b.height);
    return minHeight > 0 ? overlapY / minHeight : 0;
  }

  double _calculateHorizontalOverlap(Rectangle<double> a, Rectangle<double> b) {
    final overlapX = max(0, min(a.right, b.right) - max(a.left, b.left));
    final minWidth = min(a.width, b.width);
    return minWidth > 0 ? overlapX / minWidth : 0;
  }
}

// Classe helper per struttura tabella
class TableStructure {
  final List<List<TableCell>> rows;
  final List<List<TableCell>> columns;
  final int startRow;
  final int endRow;
  final int startCol;
  final int endCol;

  TableStructure({
    required this.rows,
    required this.columns,
    required this.startRow,
    required this.endRow,
    required this.startCol,
    required this.endCol,
  });
}

// Estensione per Rectangle
extension RectangleExtension on Rectangle<double> {
  double get right => left + width;
  double get bottom => top + height;
  Point<double> get center => Point(left + width / 2, top + height / 2);
  double get area => width * height;
}