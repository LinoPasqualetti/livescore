///////// lib/widgets/main_scaffold.dart
import 'package:flutter/material.dart';
import 'persistent_sidebar.dart';

class MainScaffold extends StatelessWidget {
  final Widget body;
  final String title;
  final List<Widget>? actions;
  final bool showConsole;
  final VoidCallback onToggleConsole;
  final VoidCallback onChangeBackground;
  final String databaseStatus;
  final bool isLoading;
  final VoidCallback onRefresh;
  final VoidCallback onClearLog;

  const MainScaffold({
    Key? key,
    required this.body,
    required this.title,
    this.actions,
    required this.showConsole,
    required this.onToggleConsole,
    required this.onChangeBackground,
    required this.databaseStatus,
    required this.isLoading,
    required this.onRefresh,
    required this.onClearLog,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.terminal),
            onPressed: onToggleConsole,
            tooltip: showConsole ? 'Nascondi Log' : 'Mostra Log',
          ),
          IconButton(
            icon: const Icon(Icons.photo),
            onPressed: onChangeBackground,
            tooltip: 'Cambia Background',
          ),
          if (actions != null) ...actions!,
        ],
      ),
      body: PersistentSidebar(
        child: body,
        currentAppBarTitle: title,
        currentDatabaseStatus: databaseStatus,
        isLoading: isLoading,
        onRefresh: onRefresh,
        onClearLog: onClearLog,
      ),
    );
  }
}