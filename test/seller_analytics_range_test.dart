import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/marketplace_growth_pages.dart';

void main() {
  group('sellerAnalyticsTimestampInRange', () {
    final cutoff = DateTime.utc(2026, 12, 1);

    test('includes events on or after the selected cutoff', () {
      expect(sellerAnalyticsTimestampInRange('2026-12-01T00:00:00Z', cutoff), isTrue);
      expect(sellerAnalyticsTimestampInRange('2026-12-16T12:00:00Z', cutoff), isTrue);
    });

    test('excludes events before the selected cutoff', () {
      expect(sellerAnalyticsTimestampInRange('2026-11-30T23:59:59Z', cutoff), isFalse);
    });

    test('excludes missing or invalid timestamps in bounded ranges', () {
      expect(sellerAnalyticsTimestampInRange(null, cutoff), isFalse);
      expect(sellerAnalyticsTimestampInRange('not-a-date', cutoff), isFalse);
    });

    test('includes historical events for all-time range', () {
      expect(sellerAnalyticsTimestampInRange(null, null), isTrue);
      expect(sellerAnalyticsTimestampInRange('invalid', null), isTrue);
    });
  });
}
