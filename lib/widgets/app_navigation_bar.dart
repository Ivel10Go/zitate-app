import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Untere Navigationsleiste der drei Haupt-Tabs.
///
/// Bewusst kein Material-`NavigationBar`: die App nutzt eckige Formen und
/// Haarlinien statt Pillen und Schatten. Jeder Eintrag ist trotzdem ein
/// volles 64dp-Touch-Ziel, gibt haptisches Feedback und meldet sich für
/// Screenreader als ausgewählter Tab.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    super.key,
  });

  final int selectedIndex;

  /// Wird mit dem Branch-Index gerufen — auch beim Tippen auf den bereits
  /// aktiven Tab, damit die Shell dann auf dessen Startroute zurückspringen
  /// kann (z. B. von `/quiz` zurück auf `/`).
  final ValueChanged<int> onDestinationSelected;

  static const _destinations = <_NavDestination>[
    _NavDestination(
      label: 'Heute',
      icon: Icons.wb_sunny_outlined,
      activeIcon: Icons.wb_sunny,
    ),
    _NavDestination(
      label: 'Favoriten',
      icon: Icons.favorite_border,
      activeIcon: Icons.favorite,
    ),
    _NavDestination(
      label: 'Einstellungen',
      icon: Icons.tune_outlined,
      activeIcon: Icons.tune,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: <Widget>[
              for (var index = 0; index < _destinations.length; index++)
                Expanded(
                  child: _NavItem(
                    destination: _destinations[index],
                    isActive: index == selectedIndex,
                    onTap: () => onDestinationSelected(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.isActive,
    required this.onTap,
  });

  final _NavDestination destination;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isActive
        ? scheme.onSurface
        : scheme.onSurface.withValues(alpha: 0.62);

    return Semantics(
      selected: isActive,
      button: true,
      label: destination.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: () {
          if (!isActive) {
            HapticFeedback.selectionClick();
          }
          onTap();
        },
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            // Aktiver Tab: rote Linie an der Oberkante, wie ein Lesezeichen.
            Positioned(
              top: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: isActive ? 32 : 0,
                height: 2,
                color: scheme.primary,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  isActive ? destination.activeIcon : destination.icon,
                  size: 24,
                  color: color,
                ),
                const SizedBox(height: 4),
                Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.ibmPlexSans(
                    fontSize: 12,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NavDestination {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}
