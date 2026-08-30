import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/shared/utils/dates.dart';

// 2026-08-30 is a Sunday; 2026-08-24 the Monday of that week.
void main() {
  group('localWeekStart', () {
    test('returns local midnight of the week\'s Monday', () {
      expect(localWeekStart(DateTime(2026, 8, 30, 15, 40)),
          DateTime(2026, 8, 24));
      expect(localWeekStart(DateTime(2026, 8, 25, 6)),
          DateTime(2026, 8, 24));
      expect(localWeekStart(DateTime(2026, 8, 24, 0, 0, 1)),
          DateTime(2026, 8, 24));
    });

    test('wraps into the previous month when the week crosses it', () {
      // Sep 1 2026 is a Tuesday, so its week starts on Aug 31.
      expect(localWeekStart(DateTime(2026, 9, 1)), DateTime(2026, 8, 31));
    });
  });

  group('historyDateLabel', () {
    final now = DateTime(2026, 8, 30, 18);

    test('labels today and yesterday relative to now', () {
      expect(historyDateLabel(now, now: now), 'Today');
      expect(historyDateLabel(now.subtract(const Duration(days: 1)), now: now),
          'Yesterday');
    });

    test('falls back to a short date for older days', () {
      expect(historyDateLabel(DateTime(2026, 8, 19), now: now), 'Aug 19');
    });

    test('yesterday across a month boundary', () {
      expect(historyDateLabel(DateTime(2026, 8, 31, 9), now: DateTime(2026, 9, 1, 8)),
          'Yesterday');
    });
  });

  test('fullDateLabel includes the year', () {
    expect(fullDateLabel(DateTime(2026, 8, 19, 7, 30)), 'Aug 19, 2026');
  });
}
