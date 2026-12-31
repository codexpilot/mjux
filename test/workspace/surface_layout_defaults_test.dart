import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/mjux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('spanning layouts share the lower pair width requirements', () async {
    final defaults = await SurfaceLayoutDefaults.load(
      layoutByBars: {'2': 'L1', '4': 'L3J', '5': 'L3H', '6': 'L3I'},
    );
    expect(
      [for (var i = 3; i <= 6; i++) defaults.layoutFor(i)],
      ['L1', 'L3J', 'L3H', 'L3I'],
    );
  });

  test(
    'bundled MJUX defaults cover all four classes and unbounded Ultra',
    () async {
      final defaults = await SurfaceLayoutDefaults.load();
      expect(
        [for (var bars = 0; bars <= 8; bars++) defaults.layoutFor(bars)],
        [null, null, 'L1', 'L1', 'L2', 'L2B', 'L3', 'L3B', 'L3B'],
      );
      expect(defaults.layoutFor(100), 'L3B');
      expect(defaults.layoutFor(5), 'L2B');
    },
  );

  test('a developer mapping replaces all defaults even when sparse', () async {
    final single = await SurfaceLayoutDefaults.load(layoutByBars: {'2': 'L1'});
    expect(single.layoutFor(12), 'L1');

    final defaults = await SurfaceLayoutDefaults.load(
      layoutByBars: {'10': 'L4', '5': 'L2A', '2': 'L1', '7': 'L3B'},
    );
    expect(defaults.layoutFor(4), 'L1');
    expect(defaults.layoutFor(6), 'L2A');
    expect(defaults.layoutFor(9), 'L3B');
    expect(defaults.layoutFor(10), 'L4');
    expect(defaults.layoutFor(12), 'L4');
  });

  test('all three major positions require at least seven Bars', () async {
    for (final code in ['L3A', 'L3B', 'L3C']) {
      final layouts = await SurfaceLayoutDefaults.load(
        layoutByBars: {'6': 'L3', '7': code},
      );
      expect(layouts.layoutFor(6), 'L3');
      expect(layouts.layoutFor(7), code);
      expect(layouts.layoutFor(10), code);
      await expectLater(
        SurfaceLayoutDefaults.load(layoutByBars: {'6': code}),
        throwsFormatException,
      );
    }
  });

  test('comparison layouts count each stacked column once', () async {
    for (final (code, minimum) in [
      ('L3D', 5),
      ('L3E', 5),
      ('L3F', 5),
      ('L3G', 5),
      ('L4A', 4),
    ]) {
      final layouts = await SurfaceLayoutDefaults.load(
        layoutByBars: {'$minimum': code},
      );
      expect(layouts.layoutFor(minimum - 1), isNull);
      expect(layouts.layoutFor(minimum), code);
      expect(layouts.layoutFor(9), code);
      await expectLater(
        SurfaceLayoutDefaults.load(layoutByBars: {'${minimum - 1}': code}),
        throwsFormatException,
      );
    }
  });

  test('rejects invalid minimums and unknown codes', () async {
    for (final mapping in <Map<String, Object?>>[
      {},
      {'1': 'L1'},
      {'3': 'L2'},
      {'4': 'L2B'},
      {'6': 'L4'},
      {'7': 'L3K'},
      {'4': 'L3H'},
      {'4': 'L3I'},
      {'3': 'L3J'},
      {'7': 'L4B'},
      {'7+': 'L3A'},
      {'07': 'L3A'},
      {'7': 'L5'},
      {'7': null},
    ]) {
      await expectLater(
        SurfaceLayoutDefaults.load(layoutByBars: mapping),
        throwsFormatException,
        reason: mapping.toString(),
      );
    }
  });
}
