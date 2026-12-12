/// Destination state management for MJUX workspace navigation.
///
/// This module manages the visibility, ordering, and selection state of
/// navigation destinations based on dock configuration and policies.
library;

import 'package:flutter/foundation.dart';

import 'dock_placement.dart';

/// Callback type for destination selection events.
///
/// Returns a Future to allow async navigation with draft guards.
typedef DestinationSelectedCallback = Future<void> Function(String destinationId);

/// State of a single navigation destination.
///
/// Tracks whether the destination is visible in the dock, currently active,
/// and its position in the dock order.
@immutable
class DestinationState {
  /// Creates a destination state.
  const DestinationState({
    required this.destinationId,
    required this.isInDock,
    required this.isActive,
    required this.dockIndex,
  });

  /// Unique identifier for this destination.
  final String destinationId;

  /// Whether this destination is visible in the dock (not drawer-only).
  ///
  /// For [DockItemPolicy.unlimitedScrolling], all destinations are in dock.
  /// For [DockItemPolicy.fixedCount], only first N destinations are in dock.
  final bool isInDock;

  /// Whether this destination is currently selected.
  final bool isActive;

  /// Position in the dock order.
  ///
  /// - 0-based index if [isInDock] is true
  /// - -1 if drawer-only (not in dock)
  final int dockIndex;

  /// Creates a copy of this state with the given fields replaced.
  DestinationState copyWith({
    String? destinationId,
    bool? isInDock,
    bool? isActive,
    int? dockIndex,
  }) {
    return DestinationState(
      destinationId: destinationId ?? this.destinationId,
      isInDock: isInDock ?? this.isInDock,
      isActive: isActive ?? this.isActive,
      dockIndex: dockIndex ?? this.dockIndex,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DestinationState &&
          runtimeType == other.runtimeType &&
          destinationId == other.destinationId &&
          isInDock == other.isInDock &&
          isActive == other.isActive &&
          dockIndex == other.dockIndex;

  @override
  int get hashCode =>
      destinationId.hashCode ^
      isInDock.hashCode ^
      isActive.hashCode ^
      dockIndex.hashCode;

  @override
  String toString() => 'DestinationState('
      'id: $destinationId, '
      'inDock: $isInDock, '
      'active: $isActive, '
      'index: $dockIndex)';
}

/// Controller for managing destination visibility and state in the dock.
///
/// Applies dock configuration policies to determine which destinations
/// appear in the dock vs drawer-only.
class DockController {
  /// Creates a dock controller.
  DockController({
    required this.configuration,
    required this.authorizedDestinationIds,
    required this.activeDestinationId,
    required this.onDestinationSelected,
  });

  /// Current dock configuration.
  final DockConfiguration configuration;

  /// List of destination IDs the user is authorized to access.
  ///
  /// Order matters - first items get priority in fixed-count mode.
  final List<String> authorizedDestinationIds;

  /// Currently active destination ID.
  final String activeDestinationId;

  /// Callback invoked when a destination is selected.
  final DestinationSelectedCallback onDestinationSelected;

  /// Gets the state of all destinations based on current configuration.
  ///
  /// Applies the [DockItemPolicy] to determine visibility:
  /// - [DockItemPolicy.unlimitedScrolling]: All destinations in dock
  /// - [DockItemPolicy.fixedCount]: First N in dock, rest drawer-only
  List<DestinationState> getDestinationStates() {
    if (configuration.itemPolicy == DockItemPolicy.unlimitedScrolling) {
      // All destinations appear in dock
      return authorizedDestinationIds.asMap().entries.map((entry) {
        return DestinationState(
          destinationId: entry.value,
          isInDock: true,
          isActive: entry.value == activeDestinationId,
          dockIndex: entry.key,
        );
      }).toList();
    } else {
      // Fixed count mode
      final limit = configuration.fixedItemCount ?? 3;
      return authorizedDestinationIds.asMap().entries.map((entry) {
        final inDock = entry.key < limit;
        return DestinationState(
          destinationId: entry.value,
          isInDock: inDock,
          isActive: entry.value == activeDestinationId,
          dockIndex: inDock ? entry.key : -1,
        );
      }).toList();
    }
  }

  /// Gets only the destinations that should appear in the dock.
  List<DestinationState> getVisibleInDock() {
    return getDestinationStates().where((state) => state.isInDock).toList();
  }

  /// Gets only the destinations that should appear in the drawer.
  ///
  /// Returns empty list for [DockItemPolicy.unlimitedScrolling].
  List<DestinationState> getDrawerOnly() {
    return getDestinationStates().where((state) => !state.isInDock).toList();
  }

  /// Gets the state of a specific destination.
  ///
  /// Returns null if the destination ID is not in the authorized list.
  DestinationState? getDestinationState(String destinationId) {
    final states = getDestinationStates();
    try {
      return states.firstWhere((state) => state.destinationId == destinationId);
    } catch (_) {
      return null;
    }
  }

  /// Gets the index of the active destination in the dock.
  ///
  /// Returns -1 if the active destination is not in the dock.
  int getActiveDockIndex() {
    final states = getDestinationStates();
    try {
      final activeState = states.firstWhere((state) => state.isActive);
      return activeState.dockIndex;
    } catch (_) {
      return -1;
    }
  }

  /// Handles destination selection with the callback.
  Future<void> selectDestination(String destinationId) async {
    if (!authorizedDestinationIds.contains(destinationId)) {
      throw ArgumentError(
        'Destination $destinationId is not in the authorized list',
      );
    }
    await onDestinationSelected(destinationId);
  }
}
