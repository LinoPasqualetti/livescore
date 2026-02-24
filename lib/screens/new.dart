// Modifica la funzione che salva i PDF/CSV temporanei
Future<void> _esportaSezioni() async {
  try {
    // 🔴 CAMBIAMENTO QUI: usa getTemporaryDirectory() invece di getApplicationDocumentsDirectory()
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(dir.path, 'pdf_cache'));

    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    // ... resto del codice ...
  }
} // Modifica la funzione che salva i PDF/CSV temporanei

Future<void> _esportaSezioni() async {
  try {
    // 🔴 CAMBIAMENTO QUI: usa getTemporaryDirectory() invece di getApplicationDocumentsDirectory()
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(dir.path, 'pdf_cache'));

    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    // ... resto del codice ...
  }
}