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

String? _lookup(
  BuildContext context,
  UxTextReference ref,
  Map<String, Object>? args, {
  String? suffix,
  bool shared = false,
}) {
  final scope = JuxLocalizationScope.of(context);
  final tag = JuxLocalizationScope.localeOf(context);
  MessageLookupResult? find(String locale) => lookupMessage(
    localeTag: locale,
    reference: ref,
    suffix: suffix,
    runtimePacks: scope.runtimePacks,
    bundledPacks: shared
        ? [...scope.bundledPacks, ...defaultMessages]
        : scope.bundledPacks,
    expectedArgs: args?.keys.toSet() ?? const {},
  );
  final hit = find(tag) ?? (shared && tag != 'en' ? find('en') : null);
  if (hit == null && (!shared || ref.fallback.isEmpty)) return null;
  return interpolateMessage(
    hit?.message ?? ref.fallback,
    (name) => args?[name] == null
        ? ''
        : scope.formatter.argument(args![name]!, hit?.locale ?? 'en'),
  );
}

ResolvedText resolveText(
  BuildContext context,
  UxTextReference textRef, {
  Map<String, Object>? args,
}) {
  String? read([String? suffix]) =>
      _lookup(context, textRef, args, suffix: suffix);
  final name = read() ?? textRef.fallback;
  final spoken = read('accessibleName');
  final hint = read('hint');
  return ResolvedText(
    name: name,
    accessibleName: spoken == null || spoken.contains(name)
        ? spoken
        : '$name, $spoken',
    hint: hint == name || hint == spoken ? null : hint,
    tooltip: read('tooltip'),
  );
}

ResolvedText resolveBindingText(
  BuildContext context, {
  Map<String, Object>? args,
}) => resolveText(context, UxBindingScope.of(context).textRef, args: args);
String resolveName(
  BuildContext context,
  UxTextReference textRef, {
  Map<String, Object>? args,
}) => _lookup(context, textRef, args) ?? textRef.fallback;
String resolveBindingName(BuildContext context, {Map<String, Object>? args}) =>
    resolveName(context, UxBindingScope.of(context).textRef, args: args);
String resolveSharedMessage(
  BuildContext context,
  String key, {
  String? fallback,
  Map<String, Object>? args,
}) =>
    _lookup(
      context,
      UxTextReference.single(key, fallback ?? ''),
      args,
      shared: true,
    ) ??
    'Unavailable';

/// One semantic action for a custom button, including its decorative children.
/// Keep native editing widgets outside this wrapper.
class UxAction extends StatelessWidget {
  const UxAction({
    super.key,
    required this.target,
    required this.text,
    required this.onTap,
    required this.child,
    this.selected,
    this.value,
  });
  final UxTargetPath? target;
  final ResolvedText text;
  final VoidCallback? onTap;
  final Widget child;
  final bool? selected;
  final String? value;

  @override
  Widget build(BuildContext context) => Semantics(
    identifier: target?.encoded,
    container: true,
    button: true,
    enabled: onTap != null,
    selected: selected,
    label: text.accessible,
    hint: text.hint,
    value: value,
    excludeSemantics: true,
    onTap: onTap,
    child: child,
  );
}

/// Preserve editing, checked state and built-in actions on one native control.
class UxNativeControl extends StatelessWidget {
  const UxNativeControl({
    super.key,
    required this.target,
    required this.child,
    this.text,
  });
  final UxTargetPath? target;
  final Widget child;
  final ResolvedText? text;
  @override
  Widget build(BuildContext context) {
    if (target == null) return child;
    final extra = text?.accessibleName?.replaceFirst(text!.name, '').trim();
    return MergeSemantics(
      child: Semantics(
        identifier: target!.encoded,
        label: extra == null || extra.isEmpty ? null : extra,
        hint: text?.hint,
        child: child,
      ),
    );
  }
}
