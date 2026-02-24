// lib/widgets/persistent_sidebar.dart - VERSIONE AGGIORNATA
import 'package:flutter/material.dart';
import 'package:livescore/screens/elenco_volumi_catalogo_screen.dart';
import 'package:livescore/screens/gestione_dati_globali_screen.dart';
import 'package:livescore/screens/dichiarazione_file_volume_screen.dart';
import 'package:livescore/screens/popola_cataloghi_screen.dart';
import 'package:livescore/screens/gestione_indici_screen.dart';
import 'package:livescore/screens/esporta_catalogo_csv_screen.dart';
import 'package:livescore/screens/csv_viewer_screen.dart';

// ENUM per la posizione della sidebar
enum SidebarPosition {
  left,     // Verticale a sinistra
  top,      // Orizzontale sotto l'appbar
}

class PersistentSidebar extends StatefulWidget {
  final Widget child;
  final SidebarPosition position;
  final double sidebarSize;
  final VoidCallback onRefresh;
  final VoidCallback onClearLog;
  final VoidCallback? onOpenDbTools;
  final VoidCallback? onOpenPdfTools;
  final VoidCallback? onOverwriteOldDb; // NUOVO: callback per sovrascrivere VecchioDb.db

  const PersistentSidebar({
    Key? key,
    required this.child,
    required this.onRefresh,
    required this.onClearLog,
    this.onOpenDbTools,
    this.onOpenPdfTools,
    this.onOverwriteOldDb, // NUOVO
    this.position = SidebarPosition.left,
    this.sidebarSize = 60,
  }) : super(key: key);

  @override
  State<PersistentSidebar> createState() => _PersistentSidebarState();
}

class _PersistentSidebarState extends State<PersistentSidebar> {
  // Posizione del dropdown attivo
  String? _activeDropdown;
  Offset? _dropdownPosition;

  // Metodo per navigare agli screen
  void _navigateTo(BuildContext context, Widget screen) {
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
              child: _buildVerticalSidebarContent(),
            ),
          ),
        ),
        // CONTENUTO PRINCIPALE
        Expanded(child: widget.child),
      ],
    );
  }

  Widget _buildHorizontalSidebar() {
    return Stack(
      children: [
        // CONTENUTO PRINCIPALE (spostato in basso per fare spazio alla sidebar)
        Positioned.fill(
          top: widget.sidebarSize,
          child: widget.child,
        ),

        // SIDEBAR ORIZZONTALE IN ALTO (sotto l'AppBar)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: widget.sidebarSize,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.97),
              border: Border(
                bottom: BorderSide(color: Colors.grey[300]!, width: 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // SEZIONE 1: GOVERNO DEI CATALOGHI
                _buildHorizontalMenuItem(
                  title: 'Governo dei Cataloghi',
                  icon: Icons.settings,
                  sections: [
                    _buildDropdownItem(Icons.settings_applications, 'Gestione Dati Globali', () {
                      _navigateTo(context, const GestioneDatiGlobaliScreen());
                    }),
                  ],
                ),

                // SEZIONE 2: GESTIONE CATALOGO
                _buildHorizontalMenuItem(
                  title: 'Gestione Catalogo',
                  icon: Icons.library_books,
                  sections: [
                    _buildDropdownItem(Icons.analytics, 'Analisi Volumi del Catalogo', () {
                      _navigateTo(context, const ElencoVolumiCatalogoScreen());
                    }),
                  ],
                ),

                // SEZIONE 3: TRATTAMENTO SOMMARI E VOLUMI
                _buildHorizontalMenuItem(
                  title: 'Trattamento Sommari e Volumi',
                  icon: Icons.swap_horiz,
                  sections: [
                    _buildDropdownItem(Icons.file_upload, 'Importa da CSV', () {
                      _navigateTo(context, const DichiarazioneFileVolumeScreen());
                    }),
                    _buildDropdownItem(Icons.playlist_add_check, 'Popola Cataloghi', () {
                      _navigateTo(context, const PopolaCataloghiScreen());
                    }),
                    _buildDropdownItem(Icons.tune, 'Gestione Indici', () {
                      _navigateTo(context, const GestioneIndiciScreen());
                    }),
                    _buildDropdownItem(Icons.file_download, 'Esporta CSV', () {
                      _navigateTo(context, const EsportaCatalogoCsvScreen());
                    }),
                  ],
                ),

                // SEZIONE 4: STRUMENTI
                _buildHorizontalMenuItem(
                  title: 'Strumenti',
                  icon: Icons.build,
                  sections: [
                    // MODIFICA: Cambiato il testo per chiarezza
                    _buildDropdownItem(Icons.picture_as_pdf, 'Apri PDF Viewer', () {
                      widget.onOpenPdfTools?.call();
                    }),
                    _buildDropdownItem(Icons.storage, 'Strumenti DB', () {
                      widget.onOpenDbTools?.call();
                    }),
                    // NUOVO: Voce per sovrascrivere VecchioDb.db
                    _buildDropdownItem(Icons.swap_horiz, 'Sovrascrivi VecchioDb.db', () {
                      widget.onOverwriteOldDb?.call();
                    }),
                  ],
                ),

                // BOTTONI AZIONE
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: widget.onRefresh,
                      tooltip: 'Aggiorna',
                    ),
                    IconButton(
                      icon: const Icon(Icons.clear_all),
                      onPressed: widget.onClearLog,
                      tooltip: 'Pulisci Log',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // DROPDOWN VERTICALE (compare quando si clicca su una sezione)
        if (_activeDropdown != null && _dropdownPosition != null)
          Positioned(
            left: _dropdownPosition!.dx,
            top: _dropdownPosition!.dy + widget.sidebarSize,
            child: MouseRegion(
              onExit: (_) => _closeDropdown(),
              child: Container(
                width: 200,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _getDropdownItems(_activeDropdown!),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildVerticalSidebarContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // INTESTAZIONE
        _buildSidebarHeader(),
        const Divider(height: 16, thickness: 1),

        // SEZIONI ESPANDIBILI
        _buildSidebarSection(
          title: 'GOVERO CATALOGHI E COLLEZIONI',
          children: [
            _buildSidebarItem(
              icon: Icons.settings_applications,
              label: 'Gestione Dati Globali',
              onTap: () => _navigateTo(context, const GestioneDatiGlobaliScreen()),
            ),
            _buildSidebarItem(
              icon: Icons.analytics,
              label: 'Analisi Collezioni e Volumi del Catalogo',
              onTap: () => _navigateTo(context, const ElencoVolumiCatalogoScreen()),
            ),
          ],
        ),

        const Divider(height: 8, thickness: 0.5),


        _buildSidebarSection(
          title: 'TRATTAMENTO SOMMARI E VOLUMI',
          children: [
            _buildSidebarItem(
              icon: Icons.tune,
              label: 'Visione  Sommari',
             // onTap: () => _navigateTo(context, const GestioneIndiciScreen()),
                onTap: () => _navigateTo(context, const CsvViewerScreen()),
            ),
            _buildSidebarItem(
              icon: Icons.file_download,
              label: 'Produci Sommario da DB',
              onTap: () => _navigateTo(context, const EsportaCatalogoCsvScreen()),
            ),

            _buildSidebarItem(
              icon: Icons.playlist_add_check,
              label: 'Popola Cataloghi',
              onTap: () => _navigateTo(context, const PopolaCataloghiScreen()),
            ),

            _buildSidebarItem(
              icon: Icons.file_upload,
              label: 'Importa da CSV',
              onTap: () => _navigateTo(context, const DichiarazioneFileVolumeScreen()),
            ),

          ],
        ),

        const Divider(height: 8, thickness: 0.5),

        _buildSidebarSection(
          title: 'STRUMENTI',
          children: [
            _buildSidebarItem(
              icon: Icons.picture_as_pdf,
              label: 'Sommario da PDF',
              onTap: widget.onOpenPdfTools ?? () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Funzionalità PDF - In sviluppo')),
                );
              },
            ),
            _buildSidebarItem(
              icon: Icons.storage,
              label: 'Strumenti DB',
              onTap: widget.onOpenDbTools ?? () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Strumenti DB - In sviluppo')),
                );
              },
            ),
            // NUOVO: Voce per sovrascrivere VecchioDb.db
            _buildSidebarItem(
              icon: Icons.swap_horiz,
              label: 'Sovrascrivi VecchioDb.db',
              onTap: widget.onOverwriteOldDb ?? () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Sovrascrittura DB - In sviluppo')),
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
                'OPERAZIONI SISTEMA',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarSection({
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
          ),
        ),
        ...children,
      ],
    );
  }

  Widget _buildSidebarItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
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
              color: Colors.teal[700],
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

  Widget _buildHorizontalMenuItem({
    required String title,
    required IconData icon,
    required List<Widget> sections,
  }) {
    return GestureDetector(
      onTapDown: (details) {
        final RenderBox renderBox = context.findRenderObject() as RenderBox;
        final position = renderBox.localToGlobal(details.localPosition);
        setState(() {
          _activeDropdown = title;
          _dropdownPosition = Offset(position.dx - 100, position.dy);
        });
      },
      child: MouseRegion(
        onHover: (_) {
          if (_activeDropdown == null) {
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted) {
                setState(() {
                  _activeDropdown = title;
                  _dropdownPosition = _calculatePosition(title);
                });
              }
            });
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: _activeDropdown == title ? Colors.blue[50] : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: Colors.blue[700]),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.blue[700],
                ),
              ),
              Icon(
                _activeDropdown == title
                    ? Icons.arrow_drop_up
                    : Icons.arrow_drop_down,
                color: Colors.blue[700],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownItem(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          onTap();
          _closeDropdown();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Colors.grey[100]!),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: Colors.grey[700]),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _getDropdownItems(String section) {
    switch (section) {
      case 'Governo dei Cataloghi':
        return [
          _buildDropdownItem(Icons.settings_applications, 'Gestione Dati Globali', () {
            _navigateTo(context, const GestioneDatiGlobaliScreen());
          }),
        ];
      case 'Gestione Catalogo':
        return [
          _buildDropdownItem(Icons.analytics, 'Analisi Volumi del Catalogo', () {
            _navigateTo(context, const ElencoVolumiCatalogoScreen());
          }),
        ];
      case 'Trattamento Sommari e Volumi':
        return [
          _buildDropdownItem(Icons.file_upload, 'Importa da CSV', () {
            _navigateTo(context, const DichiarazioneFileVolumeScreen());
          }),
          _buildDropdownItem(Icons.playlist_add_check, 'Popola Cataloghi', () {
            _navigateTo(context, const PopolaCataloghiScreen());
          }),
          _buildDropdownItem(Icons.tune, 'Gestione Indici', () {
            _navigateTo(context, const GestioneIndiciScreen());
          }),
          _buildDropdownItem(Icons.file_download, 'Esporta CSV', () {
            _navigateTo(context, const EsportaCatalogoCsvScreen());
          }),
        ];
      case 'Strumenti':
        return [
          _buildDropdownItem(Icons.picture_as_pdf, 'Sommario da PDF', () {
            widget.onOpenPdfTools?.call();
          }),
          _buildDropdownItem(Icons.storage, 'Strumenti DB', () {
            widget.onOpenDbTools?.call();
          }),
          // NUOVO: Voce per sovrascrivere VecchioDb.db
          _buildDropdownItem(Icons.swap_horiz, 'Sovrascrivi VecchioDb.db', () {
            widget.onOverwriteOldDb?.call();
          }),
        ];
      default:
        return [];
    }
  }

  Offset _calculatePosition(String section) {
    double positionX = 0;
    final screenWidth = MediaQuery.of(context).size.width;

    switch (section) {
      case 'Governo dei Cataloghi':
        positionX = screenWidth * 0.10;
        break;
      case 'Gestione Catalogo':
        positionX = screenWidth * 0.30;
        break;
      case 'Trattamento Sommari e Volumi':
        positionX = screenWidth * 0.50;
        break;
      case 'Strumenti':
        positionX = screenWidth * 0.75;
        break;
      default:
        positionX = 0;
    }

    return Offset(positionX, widget.sidebarSize);
  }

  void _closeDropdown() {
    setState(() {
      _activeDropdown = null;
      _dropdownPosition = null;
    });
  }

  @override
  void dispose() {
    _closeDropdown();
    super.dispose();
  }
}