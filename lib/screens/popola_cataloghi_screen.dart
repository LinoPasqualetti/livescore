// lib/screens/popola_cataloghi_screen.dart - VERSIONE CON BOTTONI COMPATTI
import 'package:flutter/material.dart';
import 'package:livescore/screens/gestione_indici_screen.dart';
import 'package:livescore/screens/inserisci_nuovi_indici_screen.dart';
import 'package:livescore/screens/esporta_catalogo_csv_screen.dart';
import 'produci_sommario_pdf_screen.dart'; // Import per la nuova schermata

class PopolaCataloghiScreen extends StatelessWidget {
  const PopolaCataloghiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Popola Cataloghi'),
        backgroundColor: Colors.teal[800],
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // RIGA BOTTONI COMPATTI IN ALTO
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Azioni Rapide',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        // Bottone Gestione Indici
                        _buildCompactButton(
                          icon: Icons.tune,
                          label: 'Indici',
                          color: Colors.teal,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const GestioneIndiciScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Bottone Inserisci Indici
                        _buildCompactButton(
                          icon: Icons.add_circle_outline,
                          label: 'Nuovi',
                          color: Colors.orange,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const InserisciNuoviIndiciScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Bottone Esporta CSV
                        _buildCompactButton(
                          icon: Icons.file_download,
                          label: 'Esporta',
                          color: Colors.blue,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const EsportaCatalogoCsvScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Bottone Sommario da PDF (NUOVO)
                        _buildCompactButton(
                          icon: Icons.picture_as_pdf,
                          label: 'Sommario',
                          color: Colors.red,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ProduciSommarioPdfScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Bottone Aggiorna
                        _buildCompactButton(
                          icon: Icons.refresh,
                          label: 'Aggiorna',
                          color: Colors.green,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Cataloghi aggiornati'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 8),

                        // Bottone Configura
                        _buildCompactButton(
                          icon: Icons.settings,
                          label: 'Configura',
                          color: Colors.purple,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Configurazione'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // CARDS DESCRITTIVE
            Expanded(
              child: ListView(
                children: [
                  // Card Sommario da PDF (NUOVA)
                  Card(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            //////Trattamento di un Volume PDF inizia  dalla scelta del file
                            children: [
                              Icon(Icons.picture_as_pdf, color: Colors.red[700]),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Trattamento di un Volume PDF',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_forward, size: 18),
                                color: Colors.red,
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const ProduciSommarioPdfScreen(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Prescegliere il volume PDF da elaborare e dichiarare il suo sommario in formato strutturato.',
                            style: TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Card Gestione Indici
                  Card(
                    elevation: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.tune, color: Colors.teal[700]),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Gestione Indici',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.teal,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_forward, size: 18),
                                color: Colors.teal,
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const GestioneIndiciScreen(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Produzione e gestione degli indici di ricerca FTS5. '
                                'Ottimizza le ricerche nel catalogo.',
                            style: TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Card Inserisci Nuovi Indici
                  Card(
                    elevation: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.add_circle_outline, color: Colors.orange[700]),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Inserisci Nuovi Indici',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_forward, size: 18),
                                color: Colors.orange,
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const InserisciNuoviIndiciScreen(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Aggiungi nuovi spartiti e partiture al catalogo. '
                                'Supporta vari formati e metadati.',
                            style: TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Card Esporta Catalogo CSV
                  Card(
                    elevation: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.file_download, color: Colors.blue[700]),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Esporta Catalogo CSV',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_forward, size: 18),
                                color: Colors.blue,
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const EsportaCatalogoCsvScreen(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Esporta tutto il catalogo in formato CSV per backup '
                                'o analisi esterne.',
                            style: TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),


                ],
              ),
            ),

            // Informazioni in fondo
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info, size: 16, color: Colors.blue),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Usa i bottoni sopra per operazioni rapide o le card per descrizioni dettagliate.',
                      style: TextStyle(fontSize: 12, color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Widget per bottone compatto
  Widget _buildCompactButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 70, // Dimensioni compatte
          height: 60,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withOpacity(0.2)),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: color,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}