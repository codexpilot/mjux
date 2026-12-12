import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/src/workspace/workspace_size_class.dart';

void main() {
  group('WorkspaceSizeClass', () {
    group('fromWidth', () {
      test('classifies compact below 600dp', () {
        expect(WorkspaceSizeClass.fromWidth(0), WorkspaceSizeClass.compact);
        expect(WorkspaceSizeClass.fromWidth(100), WorkspaceSizeClass.compact);
        expect(WorkspaceSizeClass.fromWidth(599), WorkspaceSizeClass.compact);
        expect(WorkspaceSizeClass.fromWidth(599.9), WorkspaceSizeClass.compact);
      });

      test('classifies medium from 600dp to under 840dp', () {
        expect(WorkspaceSizeClass.fromWidth(600), WorkspaceSizeClass.medium);
        expect(WorkspaceSizeClass.fromWidth(600.1), WorkspaceSizeClass.medium);
        expect(WorkspaceSizeClass.fromWidth(720), WorkspaceSizeClass.medium);
        expect(WorkspaceSizeClass.fromWidth(839), WorkspaceSizeClass.medium);
        expect(WorkspaceSizeClass.fromWidth(839.9), WorkspaceSizeClass.medium);
      });

      test('classifies full from 840dp to under 1200dp', () {
        expect(WorkspaceSizeClass.fromWidth(840), WorkspaceSizeClass.full);
        expect(WorkspaceSizeClass.fromWidth(840.1), WorkspaceSizeClass.full);
        expect(WorkspaceSizeClass.fromWidth(1000), WorkspaceSizeClass.full);
        expect(WorkspaceSizeClass.fromWidth(1199), WorkspaceSizeClass.full);
        expect(WorkspaceSizeClass.fromWidth(1199.9), WorkspaceSizeClass.full);
      });

      test('classifies ultra at 1200dp and above', () {
        expect(WorkspaceSizeClass.fromWidth(1200), WorkspaceSizeClass.ultra);
        expect(WorkspaceSizeClass.fromWidth(1200.1), WorkspaceSizeClass.ultra);
        expect(WorkspaceSizeClass.fromWidth(1920), WorkspaceSizeClass.ultra);
        expect(WorkspaceSizeClass.fromWidth(3840), WorkspaceSizeClass.ultra);
      });

      test('handles exact breakpoint boundaries', () {
        // Test the critical boundaries specified in the design
        expect(WorkspaceSizeClass.fromWidth(599), WorkspaceSizeClass.compact);
        expect(WorkspaceSizeClass.fromWidth(600), WorkspaceSizeClass.medium);

        expect(WorkspaceSizeClass.fromWidth(839), WorkspaceSizeClass.medium);
        expect(WorkspaceSizeClass.fromWidth(840), WorkspaceSizeClass.full);

        expect(WorkspaceSizeClass.fromWidth(1199), WorkspaceSizeClass.full);
        expect(WorkspaceSizeClass.fromWidth(1200), WorkspaceSizeClass.ultra);
      });
    });

    group('code property', () {
      test('has correct fixed numeric codes', () {
        expect(WorkspaceSizeClass.compact.code, 1);
        expect(WorkspaceSizeClass.medium.code, 2);
        expect(WorkspaceSizeClass.full.code, 3);
        expect(WorkspaceSizeClass.ultra.code, 4);
      });
    });

    group('prefersBottomBar', () {
      test('returns true only for compact', () {
        expect(WorkspaceSizeClass.compact.prefersBottomBar, true);
        expect(WorkspaceSizeClass.medium.prefersBottomBar, false);
        expect(WorkspaceSizeClass.full.prefersBottomBar, false);
        expect(WorkspaceSizeClass.ultra.prefersBottomBar, false);
      });
    });

    group('toString', () {
      test('includes name and code', () {
        final compact = WorkspaceSizeClass.compact.toString();
        expect(compact, contains('compact'));
        expect(compact, contains('1'));

        final ultra = WorkspaceSizeClass.ultra.toString();
        expect(ultra, contains('ultra'));
        expect(ultra, contains('4'));
      });
    });

    group('auto dock resolution logic', () {
      test('compact prefers bottom bar in both LTR and RTL', () {
        // Per spec: Compact (Code 1) uses bottom bar in both directions
        final compact = WorkspaceSizeClass.fromWidth(599);
        expect(compact.prefersBottomBar, true);
      });

      test('medium and above prefer rail (not bottom bar)', () {
        // Per spec: Medium/Full/Ultra (Codes 2-4) use rails
        final medium = WorkspaceSizeClass.fromWidth(600);
        final full = WorkspaceSizeClass.fromWidth(840);
        final ultra = WorkspaceSizeClass.fromWidth(1200);

        expect(medium.prefersBottomBar, false);
        expect(full.prefersBottomBar, false);
        expect(ultra.prefersBottomBar, false);
      });
    });
  });
}
