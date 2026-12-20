import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:jcore/jux.dart';

/// Inherited window scope providing localization catalog and formatter.
///
/// Place above the Navigator or pass to overlays so dialogs and menus
/// update on locale changes. Keeps locale and pack revisions out of
/// widget identity.
class JuxLocalizationScope extends InheritedWidget {
  JuxLocalizationScope({
    super.key,
    required this.appKey,
    List<MessagePack> runtimePacks = const [],
    List<MessagePack> bundledPacks = const [],
    this.formatter = const JuxFormatter(),
    required super.child,
  }) : runtimePacks = List.unmodifiable(runtimePacks),
       bundledPacks = List.unmodifiable(bundledPacks);

  final JuxFormatter formatter;

  /// Application key for catalog scope.
  final String appKey;

  /// Runtime-loaded message packs (highest priority).
  final List<MessagePack> runtimePacks;

  /// Bundled message packs (fallback after runtime).
  final List<MessagePack> bundledPacks;

  /// Get the nearest localization scope, or null if none exists.
  static JuxLocalizationScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<JuxLocalizationScope>();
  }

  /// Get the nearest localization scope, or defaults if none exists.
  static JuxLocalizationScope of(BuildContext context) {
    return maybeOf(context) ?? _defaultScope;
  }

  static String localeOf(BuildContext context) => normalizeLocale(
    Localizations.maybeLocaleOf(context)?.toLanguageTag() ?? 'en',
  );

  @override
  bool updateShouldNotify(JuxLocalizationScope oldWidget) {
    // Compare pack lists by identity, not content
    // This keeps locale and pack revisions out of widget identity
    return formatter != oldWidget.formatter ||
        !identical(runtimePacks, oldWidget.runtimePacks) ||
        !identical(bundledPacks, oldWidget.bundledPacks) ||
        appKey != oldWidget.appKey;
  }
}

// Default bundled English pack for shared strings
final _defaultScope = JuxLocalizationScope(
  appKey: 'default',
  child: const SizedBox.shrink(),
);

// Shared defaults are separate so they cannot override metadata labels.
final defaultMessages = List<MessagePack>.unmodifiable([
  MessagePack.fromJson({
    'locale': 'en',
    'messages': {
      // Field states
      'field.required': 'Required',

      'field.error': 'Error',
      'field.retry': 'Retry',
      'field.choose': 'Choose {field}',
      'field.loadFailed': 'Could not load {field}.',
      'field.loading': 'Loading {field}…',
      'validation.choose': 'Choose {field}.',
      'type.apply': 'Use type',
      'type.pending': 'Pending',
      'layout.resizePanels': 'Resize {first} and {second}',
      'collection.list': 'List',
      'collection.grid': 'Grid',
      'collection.table': 'Table',

      // Common actions
      'command.save': 'Save',
      'command.cancel': 'Cancel',
      'command.delete': 'Delete',
      'command.close': 'Close',
      'command.ok': 'OK',

      // Selector states
      'selector.noMatch': 'No matches',
      'selector.searching': 'Searching...',
      'selector.selectOne': 'Select one',
      'selector.selected': '{count} selected',

      // Validation messages
      'validation.enterName': 'Enter a name.',
      'validation.enterField': 'Enter {field}.',
      'validation.enterValidJson': 'Enter valid JSON.',
      'validation.enterPositiveIds': 'Enter an array of positive IDs.',
      'validation.enterJsonObject': 'Enter a JSON object.',
      'validation.enterInt64': 'Enter a signed 64-bit integer.',
      'validation.enterDecimal': 'Enter a decimal number.',
      'validation.enterWholeNumber': 'Enter a whole number.',
      'validation.chooseType': 'Choose a type.',
      'validation.chooseTarget': 'Choose a target.',
      'validation.chooseValidType': 'Choose a valid type.',

      // Target kind options
      'option.targetKind.system': 'System',
      'option.targetKind.table': 'Table',
      'option.targetKind.model': 'Model',

      // Auxiliary source messages
      'source.loadFailed': 'Could not load related records.',
      'source.retry': 'Retry',
      'source.noRecords': 'No related records',
      'source.mayBeTruncated': 'Results may be incomplete.',

      // Change password dialog
      'password.title': 'Change password',
      'password.currentLabel': 'Current password',
      'password.newLabel': 'New password',
      'password.confirmLabel': 'Confirm new password',
      'password.errorEnterCurrent': 'Enter your current password.',
      'password.errorLength':
          'Use at least 8 characters and at most 72 UTF-8 bytes.',
      'password.errorMismatch': 'Passwords do not match.',
      'password.errorFailed': 'Could not change password.',
      'password.saving': 'Saving…',
      'password.change': 'Change password',

      // Workspace navigation and dialogs
      'workspace.unsavedChanges': 'Unsaved changes',
      'workspace.confirmDiscardChanges': 'Discard your changes?',
      'workspace.confirmSignOutDiscard':
          'Sign out and discard all unsaved changes?',
      'workspace.signOut': 'Sign out',
      'workspace.discard': 'Discard',
      'workspace.noActions': 'No available actions',
    },
  }),
]);

/// Formatting belongs to the window. String identifiers and raw input stay literal.
class JuxFormatter {
  const JuxFormatter();
  String argument(Object value, String tag) {
    final locale = Intl.canonicalizedLocale(tag);
    try {
      if (value is num) {
        return NumberFormat.decimalPattern(locale).format(value);
      }
      if (value is DateTime) return DateFormat.yMd(locale).format(value);
    } on Exception {
      if (tag != 'en') return argument(value, 'en');
      if (value is DateTime) return value.toIso8601String();
    }
    return value.toString();
  }

  String matches(int count, String tag) {
    final n = argument(count, tag);
    return switch (tag.split('-').first) {
      'fr' => Intl.plural(
        count,
        locale: 'fr',
        one: '$n résultat',
        other: '$n résultats',
      ),
      'ar' => Intl.plural(
        count,
        locale: 'ar',
        zero: 'لا نتائج',
        one: 'نتيجة واحدة',
        two: 'نتيجتان',
        few: '$n نتائج',
        many: '$n نتيجة',
        other: '$n نتيجة',
      ),
      _ => Intl.plural(
        count,
        locale: 'en',
        one: '$n match',
        other: '$n matches',
      ),
    };
  }
}
