import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'adaptive_quote_text.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/quote_attribution.dart';
import '../data/models/quote.dart';
import '../domain/providers/favorites_provider.dart';
import '../domain/providers/repository_providers.dart';
import '../presentation/home/widgets/tts_button.dart';
import 'category_chip.dart';

class QuoteCard extends ConsumerWidget {
  const QuoteCard({
    required this.quote,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.onShare,
    super.key,
  });

  final Quote quote;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quoteText = quote.textDe.trim().isNotEmpty
        ? quote.textDe
        : quote.textOriginal;
    final isLongQuote = _isLongQuote(quoteText);
    final isFavoriteAsync = ref.watch(isFavoriteProvider(quote.id));
    final isFavorite = isFavoriteAsync.valueOrNull ?? false;
    final scheme = Theme.of(context).colorScheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Kicker-Band (rot)
          Container(
            color: scheme.primary,
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${quoteAuthorLabel(quote).toUpperCase()}, ${quote.year}',
                    style: AppTheme.quoteCardKicker,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onShare != null)
                  IconButton(
                    onPressed: onShare,
                    icon: const Icon(Icons.ios_share_rounded),
                    iconSize: 20,
                    color: scheme.onPrimary,
                    tooltip: 'Zitat teilen',
                  ),
                IconButton(
                  onPressed: () => _toggleFavorite(context, ref, isFavorite),
                  icon: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                  ),
                  iconSize: 22,
                  color: scheme.onPrimary,
                  tooltip: isFavorite
                      ? 'Aus Favoriten entfernen'
                      : 'In Favoriten speichern',
                ),
              ],
            ),
          ),
          // Hauptkarte
          Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(
                left: BorderSide(color: scheme.onSurface, width: 1),
                right: BorderSide(color: scheme.onSurface, width: 1),
                bottom: BorderSide(color: scheme.onSurface, width: 1),
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // Zitat-Text
                      AdaptiveQuoteText(
                        text: quoteText,
                        minFontSize: isLongQuote ? 20 : 24,
                        maxFontSize: isLongQuote ? 30 : 34,
                        maxLines: isLongQuote ? 6 : 7,
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                      if (isLongQuote) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          'Gekürzt. Tippe für den vollständigen Text.',
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      // Rote Linie
                      Container(width: 28, height: 2, color: scheme.primary),
                      const SizedBox(height: 10),
                      // Attribution
                      Text(
                        quoteAuthorLabel(quote),
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (quote.source.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          quote.source.trim(),
                          style: GoogleFonts.ibmPlexSans(
                            fontSize: 14,
                            color: scheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      // Tags
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: quote.category
                            .take(3)
                            .map((String item) => CategoryChip(label: item))
                            .toList(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          TtsButton(contentId: quote.id, text: quoteText),
                          if (onTap != null) ...<Widget>[
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Erklärung lesen',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: GoogleFonts.ibmPlexSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 24,
                              color: scheme.primary,
                            ),
                          ],
                          if (trailing != null) ...<Widget>[
                            const SizedBox(width: 12),
                            Expanded(child: trailing!),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    bool isFavorite,
  ) async {
    HapticFeedback.lightImpact();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final repo = ref.read(quoteRepositoryProvider);
    try {
      if (isFavorite) {
        await repo.removeFavorite(quote.id);
      } else {
        await repo.addFavorite(quote.id);
      }
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isFavorite
                  ? 'Aus Favoriten entfernt'
                  : 'In Favoriten gespeichert',
            ),
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: 'Rückgängig',
              onPressed: () {
                if (isFavorite) {
                  repo.addFavorite(quote.id);
                } else {
                  repo.removeFavorite(quote.id);
                }
              },
            ),
          ),
        );
    } catch (error, stackTrace) {
      debugPrint('[QuoteCard] Favorite toggle failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      messenger?.showSnackBar(
        const SnackBar(
          content: Text(
            'Speichern hat nicht geklappt. Versuche es noch einmal.',
          ),
        ),
      );
    }
  }

  bool _isLongQuote(String value) {
    final words = value
        .split(RegExp(r'\s+'))
        .where((part) => part.trim().isNotEmpty)
        .length;
    return value.length > 320 || words > 60;
  }
}
