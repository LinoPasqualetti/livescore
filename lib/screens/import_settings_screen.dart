// lib/screens/import_settings_screen.dart
import 'package:flutter/material.dart';

class ImportSettingsScreen extends StatefulWidget {
  const ImportSettingsScreen({Key? key}) : super(key: key);

  @override
  _ImportSettingsScreenState createState() => _ImportSettingsScreenState();
}

class _ImportSettingsScreenState extends State<ImportSettingsScreen> {
  String _csvSeparator = ';';
  String _csvEncoding = 'UTF-8';
  bool _autoDetectTables = true;
  bool _extractImages = false;
  bool _preserveFormatting = true;
  double _confidenceThreshold = 0.7;

  final List<String> _separators = [';', ',', '\t', '|'];
  final List<String> _encodings = ['UTF-8', 'ISO-8859-1', 'Windows-1252'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Impostazioni Importazione'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveSettings,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Formato CSV
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Formato CSV',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    value: _csvSeparator,
                    decoration: const InputDecoration(
                      labelText: 'Separatore',
                      border: OutlineInputBorder(),
                    ),
                    items: _separators.map((sep) {
                      return DropdownMenuItem(
                        value: sep,
                        child: Text(sep == '\t' ? 'TAB' : sep),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() => _csvSeparator = value!);
                    },
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    value: _csvEncoding,
                    decoration: const InputDecoration(
                      labelText: 'Encoding',
                      border: OutlineInputBorder(),
                    ),
                    items: _encodings.map((enc) {
                      return DropdownMenuItem(
                        value: enc,
                        child: Text(enc),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() => _csvEncoding = value!);
                    },
                  ),

                  const SizedBox(height: 16),

                  SwitchListTile(
                    title: const Text('Include intestazioni'),
                    subtitle: const Text('Aggiungi riga di intestazione al CSV'),
                    value: true,
                    onChanged: (value) {},
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Rilevamento
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rilevamento Automatico',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  SwitchListTile(
                    title: const Text('Rileva tabelle automaticamente'),
                    subtitle: const Text('Utilizza algoritmi AI per il riconoscimento'),
                    value: _autoDetectTables,
                    onChanged: (value) {
                      setState(() => _autoDetectTables = value);
                    },
                  ),

                  const SizedBox(height: 8),

                  Slider(
                    value: _confidenceThreshold,
                    min: 0.1,
                    max: 1.0,
                    divisions: 9,
                    label: '${(_confidenceThreshold * 100).toInt()}%',
                    onChanged: (value) {
                      setState(() => _confidenceThreshold = value);
                    },
                  ),
                  const Text('Soglia di confidenza'),

                  const SizedBox(height: 16),

                  SwitchListTile(
                    title: const Text('Estrai immagini'),
                    subtitle: const Text('Salva immagini dal PDF (se presenti)'),
                    value: _extractImages,
                    onChanged: (value) {
                      setState(() => _extractImages = value);
                    },
                  ),

                  SwitchListTile(
                    title: const Text('Mantieni formattazione'),
                    subtitle: const Text('Preserva grassetti, corsivi, ecc.'),
                    value: _preserveFormatting,
                    onChanged: (value) {
                      setState(() => _preserveFormatting = value);
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Cartelle
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cartelle',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  ListTile(
                    leading: const Icon(Icons.folder),
                    title: const Text('Cartella CSV di output'),
                    subtitle: const Text('/storage/emulated/0/LiveScore/Exports'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _selectOutputFolder,
                  ),

                  const Divider(),

                  ListTile(
                    leading: const Icon(Icons.folder_open),
                    title: const Text('Cartella PDF di input'),
                    subtitle: const Text('Scelta automatica'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _selectInputFolder,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Reset
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Manutenzione',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  OutlinedButton.icon(
                    icon: const Icon(Icons.delete_sweep),
                    label: const Text('Pulisci Cache Importazioni'),
                    onPressed: _clearCache,
                  ),

                  const SizedBox(height: 12),

                  OutlinedButton.icon(
                    icon: const Icon(Icons.restore),
                    label: const Text('Ripristina Impostazioni Predefinite'),
                    onPressed: _resetToDefaults,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _saveSettings() {
    // Salva le impostazioni
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Impostazioni salvate')),
    );
  }

  void _selectOutputFolder() async {
    // Implementa selezione cartella
  }

  void _selectInputFolder() async {
    // Implementa selezione cartella
  }

  void _clearCache() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pulisci Cache'),
        content: const Text('Vuoi davvero cancellare tutti i dati temporanei delle importazioni?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ANNULLA'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('CONFERMA'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // Implementa pulizia cache
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cache pulita')),
      );
    }
  }

  void _resetToDefaults() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ripristina Predefiniti'),
        content: const Text('Vuoi davvero ripristinare tutte le impostazioni ai valori predefiniti?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ANNULLA'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('RIPRISTINA'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _csvSeparator = ';';
        _csvEncoding = 'UTF-8';
        _autoDetectTables = true;
        _extractImages = false;
        _preserveFormatting = true;
        _confidenceThreshold = 0.7;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impostazioni ripristinate')),
      );
    }
  }
}