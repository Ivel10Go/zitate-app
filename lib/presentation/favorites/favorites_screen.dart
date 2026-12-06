import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/providers/purchases_provider.dart';
import '../../core/utils/pdf_export_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/quote.dart';
import '../../domain/providers/favorites_provider.dart';
import '../../widgets/app_decorated_scaffold.dart';
import '../../widgets/android_back_guard.dart';
import '../../widgets/app_navigation_bar.dart';
import '../../widgets/quote_card.dart';
import '../loading/app_loading_screen.dart';
import '../../core/utils/user_facing_error.dart';
import '../shared/quote_insight_sheet.dart';
import '../../core/utils/share_card_renderer.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({this.showBottomNavigationBar = true, super.key});

  final bool showBottomNavigationBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoritesProvider);
    final quotes = favoritesAsync.valueOrNull ?? const <Quote>[];
    final scheme = Theme.of(context).colorScheme;

    return AndroidBackGuard(
      child: AppDecoratedScaffold(
        appBar: null,
        bottomNavigationBar: showBottomNavigationBar
            ? const AppNavigationBar(selectedIndex: 1)
            : null,
        child: Column(
          children: <Widget>[
            EditorialSectionTitle(
              label: '',
              title: 'Favoriten',
              subtitle: 'Deine gespeicherten Zitate zum Nachlesen und Teilen.',
              trailing: quotes.isEmpty
                  ? null
                  : _ExportPdfButton(quotes: quotes),
            ),
            Container(height: 1, color: scheme.outline),
            Expanded(
              child: favoritesAsync.when(
                data: (quotes) {
                  if (quotes.isEmpty) {
                    return const _FavoritesEmptyStateCard();
                  }

                  return ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      AppTheme.spacingBase,
                      AppTheme.spacingBase,
                      AppTheme.spacingBase,
                      AppTheme.spacingXl,
                    ),
                    itemCount: quotes.length,
                    itemBuilder: (context, index) {
                      final quote = quotes[index];
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: AppTheme.spacingMedium,
                        ),
                        child: QuoteCard(
                          quote: quote,
                          onShare: () =>
                              ShareCardRenderer().shareQuote(quote, context),
                          onTap: () => showQuoteInsightSheet(context, quote),
                          onLongPress: () =>
                              showQuoteInsightSheet(context, quote),
                        ),
                      );
                    },
                  );
                },
                loading: () => const AppInlineLoadingState(
                  title: 'Favoriten werden geladen',
                  subtitle: 'Gespeicherte Zitate werden zusammengestellt ...',
                ),
                error: (error, _) => AppInlineErrorState(
                  title: 'Favoriten konnten nicht geladen werden',
                  message: userFacingErrorMessage(error),
                  onRetry: () => ref.invalidate(favoritesProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// PDF-Export der Favoriten — Pro-Feature. Free-Nutzer werden zur Paywall
/// geleitet statt den Export auszuführen; der Button selbst bleibt sichtbar,
/// damit das Feature entdeckt werden kann.
class _ExportPdfButton extends ConsumerStatefulWidget {
  const _ExportPdfButton({required this.quotes});

  final List<Quote> quotes;

  @override
  ConsumerState<_ExportPdfButton> createState() => _ExportPdfButtonState();
}

class _ExportPdfButtonState extends ConsumerState<_ExportPdfButton> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await PdfExportService().exportFavorites(quotes: widget.quotes);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('PDF-Export fehlgeschlagen: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPro = ref.watch(isProProvider);

    return InkWell(
      onTap: _busy ? null : () => isPro ? _export() : context.push('/paywall'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_busy)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(
                Icons.picture_as_pdf_outlined,
                size: 18,
                color: AppColors.red,
              ),
            const SizedBox(width: 6),
            Text(
              'PDF',
              style: GoogleFonts.ibmPlexSans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.red,
                letterSpacing: 1.0,
              ),
            ),
            if (!isPro) ...<Widget>[
              const SizedBox(width: 6),
              Container(
                color: AppColors.red,
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(
                  'PRO',
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.redOnRed,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FavoritesEmptyStateCard extends StatelessWidget {
  const _FavoritesEmptyStateCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.favorite_border, size: 40, color: scheme.primary),
              const SizedBox(height: 16),
              Text(
                'Noch keine Favoriten',
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Tippe bei einem Zitat auf das Herz. Gespeicherte Zitate '
                'findest du hier und kannst sie als PDF exportieren.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () => context.go('/'),
                child: const Text('Zum heutigen Zitat'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
