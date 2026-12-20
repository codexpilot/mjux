import 'package:flutter/widgets.dart';
import 'package:jcore/jux.dart';

/// Inherited window scope providing localization catalog and formatter.
///
/// Place above the Navigator or pass to overlays so dialogs and menus
/// update on locale changes. Keeps locale and pack revisions out of
/// widget identity.
class JuxLocalizationScope extends InheritedWidget {
  const JuxLocalizationScope({
    super.key,
    required this.appKey,
    required this.runtimePacks,
    required this.bundledPacks,
    required super.child,
  });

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
    final scope = maybeOf(context);
    if (scope != null) return scope;

    // Provide defaults for hosts without a scope
    return JuxLocalizationScope(
      appKey: 'default',
      runtimePacks: const [],
      bundledPacks: _defaultBundledPacks,
      child: const SizedBox.shrink(),
    );
  }

  /// Get the active locale from Flutter's Localizations, or 'en' as fallback.
  static String localeOf(BuildContext context) {
    try {
      final locale = Localizations.maybeLocaleOf(context);
      if (locale != null) {
        return normalizeLocale(locale.toLanguageTag());
      }
    } catch (_) {
      // Localizations not available in this context
    }
    return 'en';
  }

  @override
  bool updateShouldNotify(JuxLocalizationScope oldWidget) {
    // Compare pack lists by identity, not content
    // This keeps locale and pack revisions out of widget identity
    return !identical(runtimePacks, oldWidget.runtimePacks) ||
        !identical(bundledPacks, oldWidget.bundledPacks) ||
        appKey != oldWidget.appKey;
  }
}

// Default bundled English pack for shared strings
final _defaultBundledPacks = [
  MessagePack.fromJson({
    'locale': 'en',
    'messages': {
      // Field states
      'field.required': 'Required',
      'field.loading': 'Loading...',
      'field.error': 'Error',
      'field.retry': 'Retry',
      'field.choose': 'Choose',
      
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
      'password.errorLength': 'Use at least 8 characters and at most 72 UTF-8 bytes.',
      'password.errorMismatch': 'Passwords do not match.',
      'password.errorFailed': 'Could not change password. {error}',
      'password.saving': 'Saving…',
      'password.change': 'Change password',
      
      // Workspace navigation and dialogs
      'workspace.unsavedChanges': 'Unsaved changes',
      'workspace.confirmDiscardChanges': 'Discard your changes?',
      'workspace.confirmSignOutDiscard': 'Sign out and discard all unsaved changes?',
      'workspace.signOut': 'Sign out',
      'workspace.discard': 'Discard',
      'workspace.noActions': 'No available actions',
    },
  }),
];
