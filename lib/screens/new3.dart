// Sostituisci il metodo _buildBottomBar con questo:

Widget _buildBottomBar() {
  // Verifichiamo l'orientamento
  final isPortrait = MediaQuery
      .of(context)
      .orientation == Orientation.portrait;

  return Container(
    // Aumentiamo l'altezza se siamo in verticale per ospitare due righe se necessario
    height: isPortrait ? 80 : 48,
    color: Colors.black87,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: isPortrait
        ? Column( // VERTICALE: Due righe
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Riga 1: Solo Titolo (se ci sta)
        Expanded(
          child: Center(
            child: Text(
              widget.title ?? _getFileName(),
              style: const TextStyle(color: Colors.white, fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        // Riga 2: Controlli Navigazione e Zoom compatti
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildNavigationControls(compact: true),
            const VerticalDivider(
                color: Colors.white24, indent: 10, endIndent: 10),
            _buildZoomControls(compact: true),
          ],
        ),
      ],
    )
        : Row( // ORIZZONTALE: Riga unica originale
      children: [
        Expanded(child: _buildTitleSection()),
        _buildNavigationControls(),
        const SizedBox(width: 16),
        _buildZoomControls(),
      ],
    ),
  );
}

// Metodo helper per i tasti navigazione
Widget _buildNavigationControls({bool compact = false}) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        icon: Icon(
            Icons.chevron_left, color: Colors.white, size: compact ? 20 : 24),
        onPressed: _currentPage > 1 ? () => _goToPage(_currentPage - 1) : null,
        padding: EdgeInsets.zero,
        constraints: BoxConstraints(minWidth: compact ? 30 : 36),
      ),
      Text('$_currentPage / $_totalPages',
          style: const TextStyle(color: Colors.white, fontSize: 12)),
      IconButton(
        icon: Icon(
            Icons.chevron_right, color: Colors.white, size: compact ? 20 : 24),
        onPressed: _currentPage < _totalPages ? () =>
            _goToPage(_currentPage + 1) : null,
        padding: EdgeInsets.zero,
        constraints: BoxConstraints(minWidth: compact ? 30 : 36),
      ),
    ],
  );
}