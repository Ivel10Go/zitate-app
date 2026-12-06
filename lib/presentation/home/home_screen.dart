import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/services/widget_sync_service.dart';
import '../../core/services/supabase_sync_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/constants/pro_launch_config.dart';
import '../../core/providers/purchases_provider.dart';
import '../../core/utils/share_card_renderer.dart';
import '../../core/utils/user_facing_error.dart';
import '../../data/models/daily_content.dart';
import '../../data/models/quote.dart';
import '../../data/models/thinker_quote.dart';
import '../../domain/providers/daily_content_provider.dart';
import '../../domain/providers/app_mode_provider.dart';
import '../../domain/providers/streak_provider.dart';
import '../../domain/providers/supabase_auth_provider.dart';
import '../../domain/providers/user_profile_provider.dart';
import '../../widgets/app_decorated_scaffold.dart';
import '../../widgets/android_back_guard.dart';
import '../../widgets/app_navigation_bar.dart';
import '../../widgets/adaptive_quote_text.dart';
import '../../widgets/quote_card.dart';
import '../loading/app_loading_screen.dart';
import '../shared/icon_circle.dart';
import '../shared/app_card.dart';
import '../shared/quote_insight_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({this.showBottomNavigationBar = true, super.key});

  final bool showBottomNavigationBar;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  ProviderSubscription<AsyncValue<DailyContent>>? _dailyContentSubscription;
  ProviderSubscription<AsyncValue<int>>? _streakSubscription;
  ProviderSubscription<AppMode>? _appModeSubscription;
  String? _lastWidgetSyncSignature;
  bool _widgetSyncInFlight = false;
  bool _widgetSyncNeedsRetry = false;

  /// What the last Supabase profile sync wrote, so repeat emissions of the same
  /// day for the same user do not re-issue an identical cloud write.
  String? _lastSyncedQuoteDate;
  String? _lastSyncedUserId;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..forward();

    _slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    _dailyContentSubscription = ref.listenManual<AsyncValue<DailyContent>>(
      dailyContentProvider,
      (_, asyncContent) {
        // Sync to home widget
        _syncHomeWidgetIfReady();

        // Sync daily quote date to Supabase if user is logged in
        _syncDailyQuoteDateToSupabase(asyncContent);
      },
    );
    _streakSubscription = ref.listenManual<AsyncValue<int>>(
      currentStreakProvider,
      (_, __) => _syncHomeWidgetIfReady(),
    );
    _appModeSubscription = ref.listenManual<AppMode>(
      appModeNotifierProvider,
      (_, __) => _syncHomeWidgetIfReady(),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(streakControllerProvider.notifier).logTodayAndRefresh();
        _syncHomeWidgetIfReady();
      }
    });
  }

  @override
  void dispose() {
    _dailyContentSubscription?.close();
    _streakSubscription?.close();
    _appModeSubscription?.close();
    _controller.dispose();
    super.dispose();
  }

  String _dailyContentSignature(DailyContent content) {
    return content.when(
      quote: (quote) => 'quote:${quote.id}',
      thinkerQuote: (quote) => 'thinker:${quote.id}',
    );
  }

  void _syncHomeWidgetIfReady() {
    if (_widgetSyncInFlight) {
      _widgetSyncNeedsRetry = true;
      return;
    }

    final dailyContent = ref.read(dailyContentProvider).valueOrNull;
    final streak = ref.read(currentStreakProvider).valueOrNull;
    if (dailyContent == null || streak == null) {
      return;
    }

    final modeLabel = ref.read(appModeNotifierProvider).name.toUpperCase();
    final signature =
        '${_dailyContentSignature(dailyContent)}|$streak|$modeLabel';

    if (signature == _lastWidgetSyncSignature) {
      return;
    }

    _widgetSyncInFlight = true;
    unawaited(
      _performWidgetSync(
        content: dailyContent,
        streak: streak,
        modeLabel: modeLabel,
        signature: signature,
      ),
    );
  }

  Future<void> _performWidgetSync({
    required DailyContent content,
    required int streak,
    required String modeLabel,
    required String signature,
  }) async {
    try {
      await WidgetSyncService.syncDailyContent(
        content: content,
        streakCount: streak,
        modeLabel: modeLabel,
      );
      _lastWidgetSyncSignature = signature;
    } catch (e, st) {
      debugPrint('[Home] Widget sync failed: $e');
      debugPrintStack(stackTrace: st);
    } finally {
      _widgetSyncInFlight = false;
      if (mounted) {
        if (_widgetSyncNeedsRetry) {
          _widgetSyncNeedsRetry = false;
          Future.microtask(_syncHomeWidgetIfReady);
        }
      }
    }
  }

  void _syncDailyQuoteDateToSupabase(AsyncValue<DailyContent> asyncContent) {
    final content = asyncContent.valueOrNull;
    if (content == null) {
      return;
    }

    // Only sync if user is authenticated
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      return;
    }

    // Get today's date in ISO format
    final today = DateTime.now();
    final todayStr =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

    // This runs on every emission of dailyContentProvider — including each
    // pull-to-refresh and every retry — and the payload is identical each time.
    // One write per user per day is all the cloud profile needs.
    if (_lastSyncedQuoteDate == todayStr && _lastSyncedUserId == userId) {
      return;
    }
    _lastSyncedQuoteDate = todayStr;
    _lastSyncedUserId = userId;

    unawaited(
      Future(() async {
        try {
          final supabase = SupabaseSyncService();
          final userProfile = ref.read(userProfileProvider);

          // Sync the daily quote date to Supabase user profile
          await supabase.syncUserProfileToCloud(
            userId: userId,
            historicalInterests: userProfile.historicalInterests,
            politicalLeaning: userProfile.politicalLeaning.name,
            dailyQuoteDate: todayStr,
          );

          debugPrint('[Home] Daily quote date synced to Supabase: $todayStr');
        } catch (e, st) {
          debugPrint('[Home] Failed to sync daily quote date: $e');
          debugPrintStack(stackTrace: st);
        }
      }),
    );
  }

  /// Awaits the re-resolution rather than returning immediately, so the refresh
  /// indicator stays up until there is actually something new to show.
  ///
  /// Both providers are invalidated: the carousel is fed by
  /// `premiumDailyQuotesProvider`, so refreshing only `dailyContentProvider`
  /// left the visible content untouched. Today's pick itself is cached per day
  /// by design and will usually come back identical — the value here is
  /// recovering from a transient error, not shuffling the quote.
  Future<void> _refresh() async {
    ref.invalidate(dailyContentProvider);
    ref.invalidate(premiumDailyQuotesProvider);
    await Future.wait<void>(<Future<void>>[
      ref.read(dailyContentProvider.future).then((_) {}).catchError((_) {}),
      ref.read(premiumDailyQuotesProvider.future).then((_) {}).catchError((_) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final dailyContent = ref.watch(dailyContentProvider);
    final isPro = ref.watch(isProProvider);
    final premiumQuotesAsync = isPro
        ? ref.watch(premiumDailyQuotesProvider)
        : const AsyncValue<List<Quote>>.data(<Quote>[]);

    return AndroidBackGuard(
      child: AppDecoratedScaffold(
        appBar: null,
        bottomNavigationBar: widget.showBottomNavigationBar
            ? const AppNavigationBar(selectedIndex: 0)
            : null,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: EdgeInsets.zero,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            children: <Widget>[
              EditorialSectionTitle(
                label: _mastheadDate(),
                title: 'Heute',
                subtitle: 'Ein Zitat am Tag, mit Quelle und Erklärung.',
                trailing: Text(
                  'Ausgabe ${_issueNumber()}',
                  style: AppTheme.labelSmall.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),

              // ── Daily content ────────────────────────────────────────────
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppTheme.spacingBase,
                  AppTheme.spacingBase,
                  AppTheme.spacingBase,
                  AppTheme.spacingXl,
                ),
                child: dailyContent.when(
                  data: (content) {
                    return FadeTransition(
                      opacity: _fade,
                      child: SlideTransition(
                        position: _slide,
                        child: content.when(
                          quote: (quote) {
                            final fallbackCard = QuoteCard(
                              quote: quote,
                              onShare: () => ShareCardRenderer().shareQuote(quote),
                              onTap: () =>
                                  showQuoteInsightSheet(context, quote),
                              onLongPress: () =>
                                  showQuoteInsightSheet(context, quote),
                            );

                            if (!isPro) {
                              return fallbackCard;
                            }

                            return premiumQuotesAsync.when(
                              data: (quotes) {
                                final visibleQuotes = quotes.isEmpty
                                    ? <Quote>[quote]
                                    : quotes;
                                return _MainQuoteScroller(
                                  quotes: visibleQuotes,
                                  onQuoteTap: (Quote selectedQuote) =>
                                      showQuoteInsightSheet(
                                        context,
                                        selectedQuote,
                                      ),
                                );
                              },
                              loading: () => fallbackCard,
                              error: (_, __) => fallbackCard,
                            );
                          },
                          thinkerQuote: (ThinkerQuote quote) =>
                              _ThinkerQuoteCard(quote: quote),
                        ),
                      ),
                    );
                  },
                  loading: () => const AppInlineLoadingState(
                    title: 'Das heutige Zitat wird geladen',
                    subtitle: 'Einen Moment.',
                  ),
                  error: (error, _) => AppInlineErrorState(
                    title: 'Das heutige Zitat konnte nicht geladen werden',
                    message: userFacingErrorMessage(error),
                    onRetry: () => ref.invalidate(dailyContentProvider),
                  ),
                ),
              ),

              // ── Entdecken (Denkeratlas, Quiz) ────────────────────────────
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppTheme.spacingBase,
                  0,
                  AppTheme.spacingBase,
                  AppTheme.spacingXl,
                ),
                child: const _ExploreSection(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExploreSection extends StatelessWidget {
  const _ExploreSection();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Weiterlesen',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              _ExploreLinkRow(
                icon: Icons.people_outline,
                label: 'Denkeratlas',
                description: 'Alle Denkerinnen und Denker mit ihren Zitaten',
                isProFeature: kProLaunchEnabled,
                onTap: () => context.push('/thinkers'),
              ),
              Divider(height: 1, color: scheme.outline),
              _ExploreLinkRow(
                icon: Icons.quiz_outlined,
                label: 'Zitat-Quiz',
                description: 'Erkennst du, wer es gesagt hat?',
                isProFeature: false,
                onTap: () => context.push('/quiz'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExploreLinkRow extends StatelessWidget {
  const _ExploreLinkRow({
    required this.icon,
    required this.label,
    required this.description,
    required this.isProFeature,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String description;
  final bool isProFeature;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 24, color: scheme.primary),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          label,
                          style: textTheme.titleMedium?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      if (isProFeature) ...<Widget>[
                        const SizedBox(width: 8),
                        Container(
                          color: scheme.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Text(
                            'Pro',
                            style: GoogleFonts.ibmPlexSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 24, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _ThinkerQuoteCard extends StatelessWidget {
  const _ThinkerQuoteCard({required this.quote});

  final ThinkerQuote quote;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                    width: 1,
                  ),
                ),
                child: IconCircle(
                  icon: Icons.person_outline,
                  background: Theme.of(context).colorScheme.surfaceContainer,
                  iconColor: Theme.of(context).colorScheme.primary,
                  size: 40,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      quote.author,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${quote.source}, ${quote.year}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AdaptiveQuoteText(
            text: quote.textDe,
            minFontSize: 22,
            maxFontSize: 30,
            maxLines: 7,
            style: Theme.of(context).textTheme.displayMedium,
          ),
          const SizedBox(height: 12),
          Container(
            width: 28,
            height: 2,
            color: Theme.of(context).colorScheme.primary,
          ),
        ],
      ),
    );
  }
}

class _MainQuoteScroller extends StatefulWidget {
  const _MainQuoteScroller({required this.quotes, required this.onQuoteTap});

  final List<Quote> quotes;
  final ValueChanged<Quote> onQuoteTap;

  @override
  State<_MainQuoteScroller> createState() => _MainQuoteScrollerState();
}

class _MainQuoteScrollerState extends State<_MainQuoteScroller> {
  late final PageController _pageController;
  int _currentPage = 0;
  bool _showSwipeHint = true;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Future<void>.delayed(const Duration(seconds: 6), () {
          if (mounted) {
            setState(() {
              _showSwipeHint = false;
            });
          }
        });
      }
    });
  }

  @override
  void didUpdateWidget(_MainQuoteScroller oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The feed can shrink under a page the user is already on — narrowing the
    // political lens or the interests re-resolves it to fewer quotes. The State
    // (and its controller) survives that rebuild, so without this the PageView
    // kept an out-of-range page: an empty viewport and no highlighted dot until
    // the user scrolled back by hand.
    if (widget.quotes.length != oldWidget.quotes.length &&
        _currentPage >= widget.quotes.length) {
      _currentPage = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A single quote never needs the carousel chrome (hint, fixed height,
    // dots) — render it exactly like the free daily card.
    if (widget.quotes.length <= 1) {
      final quote = widget.quotes.first;
      return QuoteCard(
        quote: quote,
        onShare: () => ShareCardRenderer().shareQuote(quote),
        onTap: () => widget.onQuoteTap(quote),
        onLongPress: () => widget.onQuoteTap(quote),
      );
    }

    final media = MediaQuery.sizeOf(context);
    final pageHeight = (media.height * 0.72).clamp(420.0, 600.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (widget.quotes.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: AnimatedOpacity(
                    opacity: _showSwipeHint ? 1 : 0,
                    duration: const Duration(milliseconds: 350),
                    child: Text(
                      'Wische zur Seite für weitere Zitate',
                      style: AppTheme.labelSmall,
                    ),
                  ),
                ),
                Text(
                  '${_currentPage + 1} von ${widget.quotes.length}',
                  style: AppTheme.labelSmall,
                ),
              ],
            ),
          ),
        SizedBox(
          height: pageHeight,
          child: PageView.builder(
            controller: _pageController,
            physics: const PageScrollPhysics(),
            itemCount: widget.quotes.length,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemBuilder: (BuildContext context, int index) {
              final quote = widget.quotes[index];
              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 20),
                child: QuoteCard(
                  quote: quote,
                  onShare: () => ShareCardRenderer().shareQuote(quote),
                  onTap: () => widget.onQuoteTap(quote),
                  onLongPress: () => widget.onQuoteTap(quote),
                ),
              );
            },
          ),
        ),
        if (widget.quotes.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(widget.quotes.length, (index) {
                final active = index == _currentPage;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

const _weekdays = <String>[
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag',
];

const _monthNames = <String>[
  'Januar',
  'Februar',
  'März',
  'April',
  'Mai',
  'Juni',
  'Juli',
  'August',
  'September',
  'Oktober',
  'November',
  'Dezember',
];

/// "Sonntag, 6. Dezember" — the masthead line above the page title.
String _mastheadDate() {
  final now = DateTime.now();
  return '${_weekdays[now.weekday - 1]}, ${now.day}. ${_monthNames[now.month - 1]}';
}

/// Running issue number, one per day since 2000-01-01, like a daily paper.
int _issueNumber() => DateTime.now().difference(DateTime(2000, 1, 1)).inDays;
