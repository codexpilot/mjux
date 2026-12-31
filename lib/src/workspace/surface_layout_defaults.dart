import 'dart:collection';

import 'package:flutter/services.dart';
import 'package:jcore/processing.dart';

/// Requested Surface layouts, keyed by inclusive whole-Bar minimums.
///
/// Load once per definition. Look up the request again as usable space changes.
/// The renderer still needs to check Panel bindings, geometry and L4 eligibility.
final class SurfaceLayoutDefaults {
  SurfaceLayoutDefaults._(this._byBars);

  final SplayTreeMap<int, String> _byBars;

  /// A developer's complete [layoutByBars] replaces all four bundled defaults.
  /// This lets a single entry such as {"2": "L1"} apply at every larger size.
  static Future<SurfaceLayoutDefaults> load({
    Map<String, Object?>? layoutByBars,
    AssetBundle? bundle,
  }) async {
    final entries = SplayTreeMap<int, String>();
    void add(Map<String, Object?> mapping, String source) {
      if (mapping.isEmpty) {
        throw FormatException('$source must contain at least one layout');
      }
      for (final entry in mapping.entries) {
        final bars = int.tryParse(entry.key);
        final code = entry.value;
        final minimum = switch (code) {
          'L1' => 2,
          'L2' || 'L3J' || 'L4A' => 4,
          'L2A' ||
          'L2B' ||
          'L3D' ||
          'L3E' ||
          'L3F' ||
          'L3G' ||
          'L3H' ||
          'L3I' => 5,
          'L3' => 6,
          'L3A' || 'L3B' || 'L3C' || 'L4' => 7,
          _ => throw FormatException('$source: Unknown layout "$code"'),
        };
        if (bars == null || bars.toString() != entry.key || bars < minimum) {
          throw FormatException(
            '$source: Invalid minimum "${entry.key}" for $code',
          );
        }
        if (entries.containsKey(bars)) {
          throw FormatException('$source: Duplicate minimum $bars');
        }
        entries[bars] = code as String;
      }
    }

    if (layoutByBars != null) {
      add(layoutByBars, 'layoutByBars');
    } else {
      for (final name in const ['compact', 'medium', 'full', 'ultra']) {
        final path = 'packages/mjux/assets/layouts/$name.json';
        final json = decodeJson(await (bundle ?? rootBundle).loadString(path));
        if (json
            case {
              'schemaVersion': 1,
              'workspaceClass': String label,
              'layoutByBars': Map<String, Object?> mapping,
            }
            when label == name) {
          add(mapping, path);
        } else {
          throw FormatException('Invalid Surface layout defaults in $path');
        }
      }
    }
    return SurfaceLayoutDefaults._(entries);
  }

  /// Returns null below the first declared minimum.
  String? layoutFor(int availableBars) {
    final minimum = _byBars.containsKey(availableBars)
        ? availableBars
        : _byBars.lastKeyBefore(availableBars);
    return minimum == null ? null : _byBars[minimum];
  }
}
