import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class AppDecoratedScaffold extends StatelessWidget {
  const AppDecoratedScaffold({
    required this.child,
    this.appBar,
    this.floatingActionButton,
    this.bottomNavigationBar,
    super.key,
  });

  final PreferredSizeWidget? appBar;
  final Widget child;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: scheme.surface,
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
      body: SafeArea(child: child),
    );
  }
}

class EditorialSectionTitle extends StatelessWidget {
  const EditorialSectionTitle({
    required this.label,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.titleStyle,
    this.subtitleStyle,
    super.key,
  });

  final String label;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final effectiveTitleStyle =
        titleStyle ?? AppTheme.masthead.copyWith(color: scheme.onSurface);
    final effectiveSubtitleStyle =
        subtitleStyle ??
        AppTheme.mastHeadSubtitle.copyWith(color: scheme.onSurfaceVariant);

    final showLabel =
        label.trim().isNotEmpty &&
        label.trim().toLowerCase() != title.trim().toLowerCase();

    return Semantics(
      header: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 96),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppTheme.spacingLarge,
            AppTheme.spacingBase,
            AppTheme.spacingLarge,
            AppTheme.spacingBase,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Die Kennzeile erscheint nur, wenn sie etwas anderes sagt als der
              // Titel — "HEUTE" über "HEUTE" war reines Rauschen.
              if (showLabel || trailing != null) ...<Widget>[
                Row(
                  children: <Widget>[
                    if (showLabel)
                      Text(
                        label,
                        style: AppTheme.labelSmall.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    if (trailing != null) ...<Widget>[
                      const Spacer(),
                      trailing!,
                    ],
                  ],
                ),
                const SizedBox(height: 6),
              ],
              Text(title, style: effectiveTitleStyle),
              const SizedBox(height: 8),
              Text(subtitle, style: effectiveSubtitleStyle),
              const SizedBox(height: 12),
              Divider(color: scheme.outline, height: 1),
            ],
          ),
        ),
      ),
    );
  }
}
