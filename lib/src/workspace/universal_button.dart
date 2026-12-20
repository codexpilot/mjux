/// Universal floating button for native workspace shell.
///
/// A circular button that floats at z-index 1000, always visible
/// above workspace content. Used for Navigation and Account buttons.
///
/// Platform-specific sizing:
/// - Material (Android/Fuchsia): 48×48dp minimum
/// - Cupertino (iOS/macOS): 44×44pt minimum
library;

import 'package:material_ui/material_ui.dart';

import 'dock_geometry.dart';

/// A circular floating button with platform-appropriate touch target.
///
/// Design specifications:
/// - Touch target: 48×48dp (Material) or 44×44pt (Cupertino)
/// - Icon size: 24dp
/// - Background: Surface color at 95% opacity
/// - Shape: Circle
/// - Shadow: 0dp 2dp 8dp rgba(0,0,0,0.1)
/// - Border: 1px solid white at 20% opacity
/// - Z-index: 1000 (via Stack ordering in shell)
///
/// Usage:
/// ```dart
/// UniversalFloatingButton(
///   onPressed: () => openNavigation(),
///   semanticLabel: 'Navigation and dock settings',
///   child: Icon(Icons.menu),
/// )
/// ```
class UniversalFloatingButton extends StatelessWidget {
  const UniversalFloatingButton({
    super.key,
    required this.onPressed,
    required this.child,
    required this.semanticLabel,
    this.identifier,
    this.enabled = true,
    this.visualSize,
  });

  /// Callback when button is pressed.
  final VoidCallback? onPressed;

  /// Icon widget to display (typically 24dp icon).
  final Widget child;

  /// Accessible label for screen readers.
  final String semanticLabel;
  final String? identifier;

  /// Whether the button is enabled.
  final bool enabled;
  final double? visualSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final size = visualSize ?? minimumWorkspaceTarget(theme.platform);

    return Semantics(
      identifier: identifier,
      excludeSemantics: true,
      onTap: enabled ? onPressed : null,
      button: true,
      label: semanticLabel,
      enabled: enabled && onPressed != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          customBorder: const CircleBorder(),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: enabled
                    ? colorScheme.surface.withValues(alpha: 0.95)
                    : colorScheme.surface.withValues(alpha: 0.5),
                shape: BoxShape.circle,
                boxShadow: enabled
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: Center(
                child: IconTheme(
                  data: IconThemeData(
                    size: 24,
                    color: enabled
                        ? colorScheme.onSurface
                        : colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
