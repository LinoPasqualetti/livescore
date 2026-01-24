// lib/widgets/typeahead_combo_box.dart

import 'package:flutter/material.dart';

class TypeAheadComboBox extends StatelessWidget {
  final String? value;
  final List<String> items;
  final String hintText;
  final IconData? icon;
  final ValueChanged<String?> onChanged;

  const TypeAheadComboBox({
    Key? key,
    this.value,
    required this.items,
    this.hintText = 'Seleziona...',
    this.icon,
    required this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(
        prefixIcon: icon != null ? Icon(icon, size: 16) : null,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        isDense: true,
      ),
      hint: Text(
        hintText,
        style: const TextStyle(fontSize: 12),
        overflow: TextOverflow.ellipsis,
      ),
      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item,
          child: Text(
            item.isEmpty ? '(Nessuno)' : item,
            style: const TextStyle(fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: onChanged,
      isExpanded: true,
      iconSize: 16,
      style: const TextStyle(fontSize: 12),
    );
  }
}