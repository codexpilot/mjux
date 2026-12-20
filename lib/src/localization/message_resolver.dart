import 'package:flutter/widgets.dart';
import 'package:jcore/jux.dart';

import 'jux_localization_scope.dart';
import 'ux_binding.dart';

/// Resolved text with all variants for a UI element.
///
/// Contains visible name, accessible name, hint, and tooltip.
class ResolvedText {
  const ResolvedText({
    required this.name,
    this.accessibleName,
    this.hint,
    this.tooltip,
  });

  /// Primary visible name (e.g., button text, field label).
  final String name;

  /// Accessible name for screen readers (defaults to name if not provided).
  String get accessible => accessibleName ?? name;

  /// Optional accessible name override.
  final String? accessibleName;

  /// Optional hint text (e.g., helper text for fields).
  final String? hint;

  /// Optional tooltip text.
  final String? tooltip;
}

/// Resolve all text variants for a UI element.
///
/// Looks up name, accessible name, hint, and tooltip in a single pass.
/// Uses the current locale from [JuxLocalizationScope.localeOf].
ResolvedText resolveText(
  BuildContext context,
  UxTextReference textRef, {
  Map<String, String>? args,
}) {
  final scope = JuxLocalizationScope.of(context);
  final locale = JuxLocalizationScope.localeOf(context);

  // Resolve primary name
  final nameResult = lookupMessage(
    localeTag: locale,
    runtimePacks: scope.runtimePacks,
    bundledPacks: scope.bundledPacks,
    bases: textRef.bases,
  );
  final name = nameResult != null
      ? _formatMessage(nameResult.message, args, locale)
      : textRef.fallback;

  // Resolve accessible name (try .accessibleName suffix)
  String? accessibleName;
  final accessibleResult = lookupMessage(
    localeTag: locale,
    runtimePacks: scope.runtimePacks,
    bundledPacks: scope.bundledPacks,
    bases: textRef.bases,
    suffix: 'accessibleName',
  );
  if (accessibleResult != null && accessibleResult.winningKey.endsWith('.accessibleName')) {
    accessibleName = _formatMessage(accessibleResult.message, args, locale);
  }

  // Resolve hint (try .hint suffix)
  String? hint;
  final hintResult = lookupMessage(
    localeTag: locale,
    runtimePacks: scope.runtimePacks,
    bundledPacks: scope.bundledPacks,
    bases: textRef.bases,
    suffix: 'hint',
  );
  if (hintResult != null && hintResult.winningKey.endsWith('.hint')) {
    hint = _formatMessage(hintResult.message, args, locale);
  }

  // Resolve tooltip (try .tooltip suffix)
  String? tooltip;
  final tooltipResult = lookupMessage(
    localeTag: locale,
    runtimePacks: scope.runtimePacks,
    bundledPacks: scope.bundledPacks,
    bases: textRef.bases,
    suffix: 'tooltip',
  );
  if (tooltipResult != null && tooltipResult.winningKey.endsWith('.tooltip')) {
    tooltip = _formatMessage(tooltipResult.message, args, locale);
  }

  return ResolvedText(
    name: name,
    accessibleName: accessibleName,
    hint: hint,
    tooltip: tooltip,
  );
}

/// Resolve text from the nearest [UxBinding] in the tree.
///
/// Convenience helper for widgets that have a binding in their context.
ResolvedText resolveBindingText(
  BuildContext context, {
  Map<String, String>? args,
}) {
  final binding = UxBindingScope.of(context);
  return resolveText(context, binding.textRef, args: args);
}

/// Resolve only the primary name without suffixes.
///
/// Narrow helper for cases where only the visible name is needed.
String resolveName(
  BuildContext context,
  UxTextReference textRef, {
  Map<String, String>? args,
}) {
  final scope = JuxLocalizationScope.of(context);
  final locale = JuxLocalizationScope.localeOf(context);

  final result = lookupMessage(
    localeTag: locale,
    runtimePacks: scope.runtimePacks,
    bundledPacks: scope.bundledPacks,
    bases: textRef.bases,
  );

  if (result == null) return textRef.fallback;
  return _formatMessage(result.message, args, locale);
}

/// Resolve name from the nearest [UxBinding].
String resolveBindingName(
  BuildContext context, {
  Map<String, String>? args,
}) {
  final binding = UxBindingScope.of(context);
  return resolveName(context, binding.textRef, args: args);
}

/// Format a message with named arguments using the specified locale.
///
/// Uses intl for locale-specific number and date formatting if needed.
String _formatMessage(
  String message,
  Map<String, String>? args,
  String localeTag,
) {
  if (args == null || args.isEmpty) return message;

  var result = message;
  for (final entry in args.entries) {
    result = result.replaceAll('{\${entry.key}}', entry.value);
  }
  return result;
}

/// Resolve a shared message by key.
///
/// For common UI strings like "Save", "Cancel", etc. that don't have
/// a specific text reference. Uses only bundled packs.
String resolveSharedMessage(
  BuildContext context,
  String key, {
  String? fallback,
  Map<String, String>? args,
}) {
  final scope = JuxLocalizationScope.of(context);
  final locale = JuxLocalizationScope.localeOf(context);

  final result = lookupMessage(
    localeTag: locale,
    runtimePacks: scope.runtimePacks,
    bundledPacks: scope.bundledPacks,
    bases: [key],
  );

  final message = result?.message ?? fallback ?? key;
  return _formatMessage(message, args, locale);
}