void _showFiltersModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Column(
        children: [
          // Titolo fisso
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Filtri Avanzati',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ),
          // Contenuto scrollabile
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                TextField(
                  controller: _autoreController,
                  decoration: const InputDecoration(labelText: 'Autore'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _strumentoController,
                  decoration: const InputDecoration(labelText: 'Strumento'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _volumeController,
                  decoration: const InputDecoration(labelText: 'Volume'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _provenienzaController,
                  decoration: const InputDecoration(labelText: 'Archivio'),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _executeQuery();
                  },
                  child: const Text('APPLICA FILTRI'),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}