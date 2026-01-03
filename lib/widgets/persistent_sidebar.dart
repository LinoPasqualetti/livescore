/////// lib/widgets/persistent_sidebar.dart - VERSIONE ADATTIVA
import 'package:flutter/material.dart';
// Importa tutti gli screen necessari
import '../screens/elenco_volumi_catalogo_screen.dart';
import '../screens/gestione_dati_globali_screen.dart';
import '../screens/dichiarazione_file_volume_screen.dart';
import '../screens/popola_cataloghi_screen.dart';
import '../screens/gestione_indici_screen.dart';
import '../screens/esporta_catalogo_csv_screen.dart';

enum SidebarPosition {
  left,     // Verticale a sinistra
  top,      // Orizzontale sotto l'appbar
}

class PersistentSidebar extends StatefulWidget {
  final Widget child;
  final String currentAppBarTitle;
  final String currentDatabaseStatus;
  final bool isLoading;
  final VoidCallback onRefresh;
  final VoidCallback onClearLog;
  final SidebarPosition position;
  final double sidebarSize; // Larghezza per left, altezza per top

  const PersistentSidebar({
    Key? key,
    required this.child,
    required this.currentAppBarTitle,
    required this.currentDatabaseStatus,
    required this.isLoading,
    required this.onRefresh,
    required this.onClearLog,
    this.position = SidebarPosition.left,
    this.sidebarSize = 200,
  }) : super(key: key);

  @override
  State<PersistentSidebar> createState() => _PersistentSidebarState();
}

class _PersistentSidebarState extends State<PersistentSidebar> {
  bool _showGestioneSistema = true;
  bool _showImportExport = true;
  bool _showStrumenti = true;

  // Metodo per navigare agli screen
  void _navigateToScreen(BuildContext context, Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.position == SidebarPosition.left) {
      return _buildVerticalSidebar();
    } else {
      return _buildHorizontalSidebar();
    }
  }

  Widget _buildVerticalSidebar() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // SIDEBAR VERTICALE SINISTRA
        Container(
          width: widget.sidebarSize,
          decoration: BoxDecoration(
            color: Colors.yellow[50],
            border: Border(right: BorderSide(color: Colors.grey[300]!)),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
              child: _buildSidebarContent(),
            ),
          ),
        ),
        // CONTENUTO PRINCIPALE
        Expanded(child: widget.child),
      ],
    );
  }

  Widget _buildHorizontalSidebar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // SIDEBAR ORIZZONTALE (sotto l'appbar)
        Container(
          height: widget.sidebarSize,
          decoration: BoxDecoration(
            color: Colors.grey[50],
            border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              width: MediaQuery.of(context).size.width,
              padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
              child: _buildHorizontalSidebarContent(),
            ),
          ),
        ),
        // CONTENUTO PRINCIPALE
        Expanded(child: widget.child),
      ],
    );
  }

  Widget _buildSidebarContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // INTESTAZIONE SIDEBAR
        _buildSidebarHeader(),
        const Divider(height: 16, thickness: 1),

        // SEZIONI ESPANDIBILI
        _buildSidebarSection(
          title: 'Tratta volumi e dati globali',
          isExpanded: _showGestioneSistema,
          onToggle: () => setState(() => _showGestioneSistema = !_showGestioneSistema),
          children: [
            _buildSidebarItem(
              icon: Icons.library_books,
              label: 'Gestione Volumi',
              onTap: () => _navigateToScreen(context, const ElencoVolumiCatalogoScreen()),
            ),
            _buildSidebarItem(
              icon: Icons.settings_applications,
              label: 'Impostazioni',
              onTap: () => _navigateToScreen(context, const GestioneDatiGlobaliScreen()),
            ),
          ],
        ),

        const Divider(height: 8, thickness: 0.5),

        _buildSidebarSection(
          title: 'IMPORT/EXPORT',
          isExpanded: _showImportExport,
          onToggle: () => setState(() => _showImportExport = !_showImportExport),
          children: [
            _buildSidebarItem(
              icon: Icons.file_upload,
              label: 'Importa da CSV',
              onTap: () => _navigateToScreen(context, const DichiarazioneFileVolumeScreen()),
            ),
            _buildSidebarItem(
              icon: Icons.playlist_add_check,
              label: 'Popola Cataloghi',
              onTap: () => _navigateToScreen(context, const PopolaCataloghiScreen()),
            ),
            _buildSidebarItem(
              icon: Icons.tune,
              label: 'Gestione Indici',
              onTap: () => _navigateToScreen(context, const GestioneIndiciScreen()),
            ),
            _buildSidebarItem(
              icon: Icons.file_download,
              label: 'Esporta CSV',
              onTap: () => _navigateToScreen(context, const EsportaCatalogoCsvScreen()),
            ),
          ],
        ),

        const Divider(height: 8, thickness: 0.5),

        _buildSidebarSection(
          title: 'STRUMENTI',
          isExpanded: _showStrumenti,
          onToggle: () => setState(() => _showStrumenti = !_showStrumenti),
          children: [
            _buildSidebarItem(
              icon: Icons.picture_as_pdf,
              label: 'Sommario da PDF',
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Funzionalità PDF - In sviluppo')),
                );
              },
              color: Colors.red,
            ),
            _buildSidebarItem(
              icon: Icons.build,
              label: 'Strumenti DB',
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Strumenti DB - In sviluppo')),
                );
              },
            ),
          ],
        ),

        const SizedBox(height: 16),
        _buildActionButtons(),
      ],
    );
  }

  Widget _buildHorizontalSidebarContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // INTESTAZIONE ORIZZONTALE
        _buildHorizontalHeader(),
        const SizedBox(height: 8),

        // SEZIONI IN ORIZZONTALE
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            // GESTIONE SISTEMA
            _buildHorizontalSection(
              title: 'Gestione Sistema',
              children: [
                _buildHorizontalItem(
                  icon: Icons.library_books,
                  label: 'Volumi',
                  onTap: () => _navigateToScreen(context, const ElencoVolumiCatalogoScreen()),
                ),
                _buildHorizontalItem(
                  icon: Icons.settings_applications,
                  label: 'Impostazioni',
                  onTap: () => _navigateToScreen(context, const GestioneDatiGlobaliScreen()),
                ),
              ],
            ),

            // IMPORT/EXPORT
            _buildHorizontalSection(
              title: 'Import/Export',
              children: [
                _buildHorizontalItem(
                  icon: Icons.file_upload,
                  label: 'Importa CSV',
                  onTap: () => _navigateToScreen(context, const DichiarazioneFileVolumeScreen()),
                ),
                _buildHorizontalItem(
                  icon: Icons.playlist_add_check,
                  label: 'Popola',
                  onTap: () => _navigateToScreen(context, const PopolaCataloghiScreen()),
                ),
                _buildHorizontalItem(
                  icon: Icons.tune,
                  label: 'Indici',
                  onTap: () => _navigateToScreen(context, const GestioneIndiciScreen()),
                ),
                _buildHorizontalItem(
                  icon: Icons.file_download,
                  label: 'Esporta CSV',
                  onTap: () => _navigateToScreen(context, const EsportaCatalogoCsvScreen()),
                ),
              ],
            ),

            // STRUMENTI
            _buildHorizontalSection(
              title: 'Strumenti',
              children: [
                _buildHorizontalItem(
                  icon: Icons.picture_as_pdf,
                  label: 'PDF',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('PDF - In sviluppo')),
                    );
                  },
                  color: Colors.red,
                ),
                _buildHorizontalItem(
                  icon: Icons.build,
                  label: 'DB Tools',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('DB Tools - In sviluppo')),
                    );
                  },
                ),
              ],
            ),

            // PULSANTI AZIONE ORIZZONTALI
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AZIONI',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: widget.onRefresh,
                        icon: const Icon(Icons.refresh, size: 14),
                        label: const Text('AGGIORNA', style: TextStyle(fontSize: 10)),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: widget.onClearLog,
                        icon: const Icon(Icons.clear_all, size: 14),
                        label: const Text('LOG', style: TextStyle(fontSize: 10)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSidebarHeader() {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.album, color: Colors.teal[700], size: 20),
              const SizedBox(width: 8),
              const Text(
                'CATALOGO',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (widget.isLoading)
            Row(
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.teal[700],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Caricamento...',
                    style: const TextStyle(fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          else
            Text(
              widget.currentDatabaseStatus,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }

  Widget _buildHorizontalHeader() {
    return Row(
      children: [
        Icon(Icons.album, color: Colors.teal[700], size: 20),
        const SizedBox(width: 8),
        Text(
          widget.currentDatabaseStatus,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (widget.isLoading)
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.teal[700],
              ),
            ),
          ),
        const Spacer(),
        IconButton(
          icon: const Icon(Icons.refresh, size: 18),
          onPressed: widget.onRefresh,
          tooltip: 'Aggiorna',
        ),
        IconButton(
          icon: const Icon(Icons.clear_all, size: 18),
          onPressed: widget.onClearLog,
          tooltip: 'Pulisci Log',
        ),
      ],
    );
  }

  Widget _buildSidebarSection({
    required String title,
    required bool isExpanded,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
            child: Row(
              children: [
                Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 16,
                  color: Colors.grey[600],
                ),
                const SizedBox(width: 4),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isExpanded) ...[
          const SizedBox(height: 4),
          ...children,
          const SizedBox(height: 4),
        ],
      ],
    );
  }

  Widget _buildHorizontalSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: children,
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8.0),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: color ?? Colors.teal[700],
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: color ?? Colors.teal[700],
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: widget.onRefresh,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('AGGIORNA'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                textStyle: const TextStyle(fontSize: 11),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: widget.onClearLog,
              icon: const Icon(Icons.clear_all, size: 16),
              label: const Text('PULISCI LOG'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                textStyle: const TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
      ),
    );
  }
}