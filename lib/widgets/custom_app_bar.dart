////// lib/widgets/custom_app_bar.dart
import 'package:flutter/material.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String screenName;
  final String? subtitle1;
  final String? subtitle2;
  final List<Widget>? actions;
  final Color backgroundColor;
  final bool centerTitle;

  const CustomAppBar({
    super.key,
    required this.screenName,
    this.subtitle1,
    this.subtitle2,
    this.actions,
    this.backgroundColor = Colors.teal,
    this.centerTitle = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight * 1.4);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: backgroundColor,
      foregroundColor: Colors.white,
      centerTitle: centerTitle,
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.library_music, size: 20),
              const SizedBox(width: 8),
              Text(
                'LiveScore - $screenName',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (subtitle1 != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle1!,
              style: const TextStyle(fontSize: 11),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ],
          if (subtitle2 != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle2!,
              style: const TextStyle(fontSize: 10, color: Colors.white70),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ],
        ],
      ),
      actions: actions,
    );
  }
}

// Versione semplificata per screen senza sottotitoli
class SimpleCustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String screenName;
  final List<Widget>? actions;
  final Color backgroundColor;

  const SimpleCustomAppBar({
    super.key,
    required this.screenName,
    this.actions,
    this.backgroundColor = Colors.teal,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: backgroundColor,
      foregroundColor: Colors.white,
      title: Row(
        children: [
          const Icon(Icons.library_music, size: 22),
          const SizedBox(width: 8),
          Text(
            'LiveScore - $screenName',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      actions: actions,
    );
  }
}