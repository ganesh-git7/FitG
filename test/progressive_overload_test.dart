import 'package:fitg/services/progressive_overload_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Epley 1RM', () {
    expect(OneRepMax.epley(100, 10), closeTo(133.33, 0.01));
    expect(OneRepMax.epley(100, 1), 100);
    expect(OneRepMax.epley(0, 5), 0);
  });

  test('total volume', () {
    expect(
      ProgressiveOverloadService.totalVolume(
          const [SetEntry(40, 12), SetEntry(45, 10), SetEntry(50, 8)]),
      1330,
    );
  });

  test('first session has no comparison', () {
    final r = ProgressiveOverloadService.compare(
        current: const [SetEntry(50, 8)]);
    expect(r.status, OverloadStatus.firstSession);
  });

  test('more reps at same weight', () {
    final r = ProgressiveOverloadService.compare(
      current: const [SetEntry(50, 10)],
      previous: const [SetEntry(50, 8)],
    );
    expect(r.status, OverloadStatus.repsIncreased);
    expect(r.isProgress, isTrue);
    expect(r.message, contains('improved your repetitions by 2'));
  });

  test('heavier load; large jump gets a safety note', () {
    final ok = ProgressiveOverloadService.compare(
      current: const [SetEntry(52.5, 8)],
      previous: const [SetEntry(50, 8)],
    );
    expect(ok.status, OverloadStatus.loadIncreased);
    expect(ok.safetyNote, isNull);

    final big = ProgressiveOverloadService.compare(
      current: const [SetEntry(60, 8)],
      previous: const [SetEntry(50, 8)],
    );
    expect(big.safetyNote, isNotNull);
  });

  test('extra set alone is NOT progressive overload', () {
    final r = ProgressiveOverloadService.compare(
      current: const [SetEntry(50, 8), SetEntry(50, 8), SetEntry(50, 8)],
      previous: const [SetEntry(50, 8), SetEntry(50, 8)],
    );
    expect(r.status, OverloadStatus.volumeOnlyIncreased);
    expect(r.isProgress, isFalse);
  });

  test('reduced and maintained', () {
    expect(
      ProgressiveOverloadService.compare(
        current: const [SetEntry(50, 6)],
        previous: const [SetEntry(50, 8)],
      ).status,
      OverloadStatus.reduced,
    );
    expect(
      ProgressiveOverloadService.compare(
        current: const [SetEntry(50, 8)],
        previous: const [SetEntry(50, 8)],
      ).status,
      OverloadStatus.maintained,
    );
  });

  test('confirmed trend needs several sessions', () {
    expect(ProgressiveOverloadService.isConfirmedTrend([100, 110]), isFalse);
    expect(
        ProgressiveOverloadService.isConfirmedTrend([100, 102, 104]), isTrue);
    expect(
        ProgressiveOverloadService.isConfirmedTrend([100, 99, 100]), isFalse);
  });
}
