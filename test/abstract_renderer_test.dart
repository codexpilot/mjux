import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart';
import 'package:mjux/mjux.dart';

/// Mock renderer for testing AbstractRenderer mixin
class MockRenderer with AbstractRenderer {
  final List<Map<String, dynamic>> stateChanges = [];
  Map<String, dynamic>? initialState;

  @override
  void onInitialState(Map<String, dynamic> state) {
    initialState = state;
  }

  @override
  void onStateChange(Map<String, dynamic> changes) {
    stateChanges.add(changes);
  }
}

void main() {
  group('AbstractRenderer - Enrollment', () {
    test('enrollRenderer subscribes to StateRouter', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', {'initial': 'value'});
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);

      expect(renderer.isEnrolled, isTrue);
      expect(renderer.router, same(router));
      expect(renderer.handle, equals(handle));
    });

    test('enrollRenderer delivers initial state', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', {
        'selectedId': '42',
        'hasChanges': false,
      });
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);

      expect(renderer.initialState, isNotNull);
      expect(renderer.initialState!['selectedId'], equals('42'));
      expect(renderer.initialState!['hasChanges'], equals(false));
    });

    test('enrollRenderer twice throws StateError', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);

      expect(
        () => renderer.enrollRenderer(router, handle),
        throwsStateError,
      );
    });

    test('enrollRenderer after unroll succeeds', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);
      renderer.unrollRenderer();
      renderer.enrollRenderer(router, handle);

      expect(renderer.isEnrolled, isTrue);
    });
  });

  group('AbstractRenderer - State Changes', () {
    test('onStateChange receives notifications', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);

      router.notify(handle, {'field1': 'value1'});
      router.notify(handle, {'field2': 'value2'});

      expect(renderer.stateChanges.length, equals(2));
      expect(renderer.stateChanges[0]['field1'], equals('value1'));
      expect(renderer.stateChanges[1]['field2'], equals('value2'));
    });

    test('multiple renderers receive same notifications', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer1 = MockRenderer();
      final renderer2 = MockRenderer();

      renderer1.enrollRenderer(router, handle);
      renderer2.enrollRenderer(router, handle);

      router.notify(handle, {'shared': 'update'});

      expect(renderer1.stateChanges.length, equals(1));
      expect(renderer2.stateChanges.length, equals(1));
      expect(renderer1.stateChanges[0]['shared'], equals('update'));
      expect(renderer2.stateChanges[0]['shared'], equals('update'));
    });

    test('sparse updates contain only changed fields', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', {
        'field1': 'initial1',
        'field2': 'initial2',
      });
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);

      router.notify(handle, {'field1': 'updated'});

      expect(renderer.stateChanges.length, equals(1));
      expect(renderer.stateChanges[0].keys, equals(['field1']));
      expect(renderer.stateChanges[0]['field1'], equals('updated'));
    });
  });

  group('AbstractRenderer - Unroll', () {
    test('unrollRenderer stops notifications', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);
      router.notify(handle, {'before': 'unroll'});

      renderer.unrollRenderer();
      router.notify(handle, {'after': 'unroll'});

      expect(renderer.stateChanges.length, equals(1));
      expect(renderer.stateChanges[0]['before'], equals('unroll'));
    });

    test('unrollRenderer is idempotent', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);
      renderer.unrollRenderer();
      renderer.unrollRenderer(); // Second call should not throw
      renderer.unrollRenderer(); // Third call should not throw

      expect(renderer.isEnrolled, isFalse);
    });

    test('unrollRenderer before enrollment is safe', () {
      final renderer = MockRenderer();

      renderer.unrollRenderer(); // Should not throw

      expect(renderer.isEnrolled, isFalse);
    });

    test('unrollRenderer does not affect other renderers', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer1 = MockRenderer();
      final renderer2 = MockRenderer();

      renderer1.enrollRenderer(router, handle);
      renderer2.enrollRenderer(router, handle);

      renderer1.unrollRenderer();
      router.notify(handle, {'afterUnroll': 'value'});

      expect(renderer1.stateChanges, isEmpty);
      expect(renderer2.stateChanges.length, equals(1));
      expect(renderer2.stateChanges[0]['afterUnroll'], equals('value'));
    });
  });

  group('AbstractRenderer - Dispose', () {
    test('disposeRenderer unrolls and clears references', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);
      renderer.disposeRenderer();

      expect(renderer.isEnrolled, isFalse);
      expect(renderer.router, isNull);
      expect(renderer.handle, isNull);

      router.notify(handle, {'afterDispose': 'value'});
      expect(renderer.stateChanges, isEmpty);
    });

    test('disposeRenderer is idempotent', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', <String, dynamic>{});
      final renderer = MockRenderer();

      renderer.enrollRenderer(router, handle);
      renderer.disposeRenderer();
      renderer.disposeRenderer(); // Second call should not throw

      expect(renderer.isEnrolled, isFalse);
    });

    test('disposeRenderer before enrollment is safe', () {
      final renderer = MockRenderer();

      renderer.disposeRenderer(); // Should not throw

      expect(renderer.isEnrolled, isFalse);
    });
  });

  group('AbstractRenderer - Integration', () {
    test('renderer lifecycle with real state changes', () {
      final router = StateRouter();
      final handle = router.register('surface.panel', {
        'selectedId': '1',
        'draft': null,
        'hasChanges': false,
      });
      final renderer = MockRenderer();

      // Enroll
      renderer.enrollRenderer(router, handle);
      expect(renderer.initialState!['selectedId'], equals('1'));

      // Select different record
      router.notify(handle, {'selectedId': '2'});
      expect(renderer.stateChanges.last['selectedId'], equals('2'));

      // Start editing
      router.notify(handle, {'draft': {'n': 'Alice'}, 'hasChanges': true});
      expect(renderer.stateChanges.last['draft'], isNotNull);
      expect(renderer.stateChanges.last['hasChanges'], isTrue);

      // Field update
      router.notify(handle, {'draft': {'n': 'Bob'}, 'hasChanges': true});
      expect(renderer.stateChanges.last['draft']['n'], equals('Bob'));

      // Save
      router.notify(handle, {
        'draft': null,
        'hasChanges': false,
        'saveSuccess': true,
      });
      expect(renderer.stateChanges.last['draft'], isNull);
      expect(renderer.stateChanges.last['hasChanges'], isFalse);

      expect(renderer.stateChanges.length, equals(4));

      // Dispose
      renderer.disposeRenderer();
      router.notify(handle, {'afterDispose': 'ignored'});
      expect(renderer.stateChanges.length, equals(4)); // No new changes
    });

    test('renderer with hierarchical state paths', () {
      final router = StateRouter();
      final appHandle = router.register('app', <String, dynamic>{});
      final workspaceHandle = router.register('app.workspace', <String, dynamic>{});
      final surfaceHandle = router.register('app.workspace.surface', <String, dynamic>{});

      final appRenderer = MockRenderer();
      final workspaceRenderer = MockRenderer();
      final surfaceRenderer = MockRenderer();

      appRenderer.enrollRenderer(router, appHandle);
      workspaceRenderer.enrollRenderer(router, workspaceHandle);
      surfaceRenderer.enrollRenderer(router, surfaceHandle);

      // Update only surface
      router.notify(surfaceHandle, {'surfaceChange': 'value'});

      expect(appRenderer.stateChanges, isEmpty);
      expect(workspaceRenderer.stateChanges, isEmpty);
      expect(surfaceRenderer.stateChanges.length, equals(1));

      // Update workspace
      router.notify(workspaceHandle, {'workspaceChange': 'value'});

      expect(appRenderer.stateChanges, isEmpty);
      expect(workspaceRenderer.stateChanges.length, equals(1));
      expect(surfaceRenderer.stateChanges.length, equals(1));
    });

    test('re-enrollment after disposal', () {
      final router = StateRouter();
      final handle = router.register('test.renderer', {'value': 1});
      final renderer = MockRenderer();

      // First enrollment
      renderer.enrollRenderer(router, handle);
      router.notify(handle, {'value': 2});
      expect(renderer.stateChanges.length, equals(1));

      // Dispose
      renderer.disposeRenderer();
      router.notify(handle, {'value': 3});
      expect(renderer.stateChanges.length, equals(1)); // No new changes

      // Re-enroll
      renderer.enrollRenderer(router, handle);
      router.notify(handle, {'value': 4});
      expect(renderer.stateChanges.length, equals(2)); // New change received

      renderer.disposeRenderer();
    });
  });
}
