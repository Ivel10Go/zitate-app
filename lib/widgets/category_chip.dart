import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class CategoryChip extends StatelessWidget {
  const CategoryChip({required this.label, this.onTap, super.key});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outline, width: 1),
        borderRadius: BorderRadius.zero,
      ),
      child: GestureDetector(
        onTap: onTap,
        child: Text(
          label,
          style: AppTheme.categoryChipLabel.copyWith(color: scheme.onSurface),
        ),
      ),
    );
  }
}
