import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/condition_checklist.dart';

void main() {
  group('ConditionChecklist', () {
    test('returns phone-specific prompts for phones and tablets', () {
      final prompts = ConditionChecklist.prompts(
        category: 'Phones & Tablets',
        languageCode: 'en',
      );
      expect(prompts, contains('Screen and touch tested'));
      expect(prompts, contains('Charging tested'));
      expect(prompts, isNot(contains('Drawers and doors tested')));
    });

    test('returns localized TV prompts in Kiswahili', () {
      final prompts = ConditionChecklist.prompts(
        category: 'TVs',
        languageCode: 'sw',
      );
      expect(prompts, contains('Picha na sauti vimejaribiwa'));
    });

    test('falls back to general prompts for unknown categories', () {
      final prompts = ConditionChecklist.prompts(
        category: 'Collectibles',
        languageCode: 'en',
      );
      expect(prompts, contains('Known faults clearly described'));
    });

    test('disclosure explicitly says checks are seller reported', () {
      final disclosure = ConditionChecklist.disclosure(
        ['Screen and touch tested'],
        languageCode: 'en',
      );
      expect(disclosure, contains('not independently verified'));
      expect(disclosure, contains('Screen and touch tested'));
    });

    test('empty checks do not add a disclosure', () {
      expect(
        ConditionChecklist.disclosure([], languageCode: 'ar'),
        isEmpty,
      );
    });
  });
}
