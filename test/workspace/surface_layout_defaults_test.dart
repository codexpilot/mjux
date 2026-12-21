import 'package:flutter_test/flutter_test.dart';
import 'package:mjux/mjux.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bundled MJUX defaults cover all four classes and unbounded Ultra',
    () async {
      final defaults = await SurfaceLayoutDefaults.load();
      expect(
        [for (var bars = 0; bars <= 8; bars++) defaults.layoutFor(bars)],
        [null, null, 'L1', 'L1', 'L2', 'L2B', 'L3', 'L3A', 'L3A'],
      );
      expect(defaults.layoutFor(100), 'L3A');
      expect(defaults.layoutFor(5), 'L2B');
    },
  );

  test('a developer mapping replaces all defaults even when sparse', () async {
    final single = await SurfaceLayoutDefaults.load(layoutByBars: {'2': 'L1'});
    expect(single.layoutFor(12), 'L1');

    final defaults = await SurfaceLayoutDefaults.load(
      layoutByBars: {'10': 'L4', '5': 'L2A', '2': 'L1', '7': 'L3A'},
    );
    expect(defaults.layoutFor(4), 'L1');
    expect(defaults.layoutFor(6), 'L2A');
    expect(defaults.layoutFor(9), 'L3A');
    expect(defaults.layoutFor(10), 'L4');
    expect(defaults.layoutFor(12), 'L4');
  });

  test('rejects invalid minimums and unknown codes', () async {
    for (final mapping in <Map<String, Object?>>[
      {},
      {'1': 'L1'},
      {'3': 'L2'},
      {'4': 'L2B'},
      {'6': 'L4'},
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
