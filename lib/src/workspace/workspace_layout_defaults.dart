import 'package:flutter/foundation.dart';

import 'dock_placement.dart';
import 'workspace_size_class.dart';

/// Server-provided defaults for the workspace settings currently supported
/// by the shared renderer. Explicit local choices take precedence.
@immutable
class WorkspaceLayoutDefaults {
  const WorkspaceLayoutDefaults({
    this.breakpointCompactToMedium = kNativeWorkspaceBreakpoint,
    this.minWidthForSideDock,
    this.placement = DockPlacement.auto,
    this.useSafeArea = true,
    this.barHeights = const BarHeights(),
  });

  final double breakpointCompactToMedium;
  final double? minWidthForSideDock;
  final DockPlacement placement;
  final bool useSafeArea;
  final BarHeights barHeights;

  /// Parses version 1 host settings. Invalid individual values are ignored;
  /// unknown schema versions are rejected so the caller can use its fallback.
  factory WorkspaceLayoutDefaults.fromJson(Map<String, dynamic> json) {
    if (json['schemaVersion'] != 1) {
      throw const FormatException('Unsupported workspace layout schema');
    }
    Map<String, dynamic> object(Object? value) =>
        value is Map<String, dynamic> ? value : const {};
    double? number(Object? value, double min, double max) =>
        value is num && value.isFinite && value >= min && value <= max
        ? value.toDouble()
        : null;
    final rules = object(json['rules']);
    final dockRules = object(rules['dock']);
    final workspaceBar = object(rules['workspaceBar']);
    final defaults = object(json['defaults']);
    final dock = object(defaults['dock']);
    final bars = object(defaults['panelBars']);
    final placement = DockPlacement.values.where(
      (value) => value.name == dock['placement'],
    );
    return WorkspaceLayoutDefaults(
      breakpointCompactToMedium:
          number(dockRules['breakpointCompactToMedium'], 1, 10000) ??
          kNativeWorkspaceBreakpoint,
      minWidthForSideDock: number(
        workspaceBar['minWidthForSideDock'],
        0,
        10000,
      ),
      placement: placement.firstOrNull ?? DockPlacement.auto,
      // Only verified device presets may default controls outside safe areas.
      // This host-only response has no verified device layer.
      useSafeArea: true,
      barHeights: BarHeights(
        dockThickness: number(dock['thicknessDp'], 32, 72),
        titleBarHeight: number(bars['titleBarHeightDp'], 36, 80) ?? 50,
        toolbarHeight: number(bars['toolbarHeightDp'], 36, 80) ?? 50,
        titleFontSize: number(bars['titleFontSizeSp'], 12, 36),
      ),
    );
  }
}

typedef WorkspaceLayoutDefaultsLoader =
    Future<WorkspaceLayoutDefaults> Function();
