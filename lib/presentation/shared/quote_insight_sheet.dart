import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/quote_attribution.dart';
import '../../core/utils/share_card_renderer.dart';
import '../../data/models/quote.dart';

/// Bottom sheet with the full quote, its explanation and context.
///
/// Shared by Home and Favoriten so both explain a quote the same way.
Future<void> showQuoteInsightSheet(BuildContext context, Quote quote) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext sheetContext) {
      final scheme = Theme.of(sheetContext).colorScheme;
      final textTheme = Theme.of(sheetContext).textTheme;
      final bodyStyle = textTheme.bodyMedium?.copyWith(
        color: scheme.onSurface,
        height: 1.6,
      );

      Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
        child: Text(
          text,
          style: textTheme.titleMedium?.copyWith(color: scheme.primary),
        ),
      );

      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (BuildContext context, ScrollController controller) {
          return ListView(
            controller: controller,
            padding: EdgeInsets.fromLTRB(
              AppTheme.spacingLarge,
              0,
              AppTheme.spacingLarge,
              AppTheme.spacingXl,
            ),
            children: <Widget>[
              SelectableText(
                quote.textDe,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontStyle: FontStyle.italic,
                  color: scheme.onSurface,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                [
                  quoteAuthorLabel(quote),
                  if (quote.source.trim().isNotEmpty) quote.source.trim(),
                ].join(', '),
                style: textTheme.bodyMedium?.copyWith(fontSize: 14),
              ),
              heading('Worum es geht'),
              Text(quote.explanationShort, style: bodyStyle),
              if (quote.explanationLong.trim().isNotEmpty) ...<Widget>[
                heading('Hintergrund'),
                Text(quote.explanationLong, style: bodyStyle),
              ],
              if (quote.funFact != null &&
                  quote.funFact!.trim().isNotEmpty) ...<Widget>[
                heading('Gut zu wissen'),
                Text(quote.funFact!, style: bodyStyle),
              ],
              const SizedBox(height: 28),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        ShareCardRenderer().shareQuote(quote, context);
                      },
                      icon: const Icon(Icons.ios_share_rounded, size: 20),
                      label: const Text('Teilen'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: const Text('Fertig'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );
    },
  );
}
