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

    test('condition grades are consistently localized and retain canonical values', () {
      final english = ConditionChecklist.conditionOptions('en');
      final swahili = ConditionChecklist.conditionOptions('sw');
      expect(english.map((row) => row['value']), contains('For parts / not working'));
      expect(swahili.first['label'], 'Mpya');
      expect(swahili.last['label'], 'Kwa vipuri / haifanyi kazi');
    });

    test('legacy condition labels normalize safely for restored drafts', () {
      expect(ConditionChecklist.canonicalCondition('Used'), 'Used - Good condition');
      expect(ConditionChecklist.canonicalCondition('Fair'), 'Used - Fair condition');
      expect(ConditionChecklist.canonicalCondition('Like New'), 'Used - Like new');
      expect(ConditionChecklist.canonicalCondition('Brand New'), 'New');
      expect(ConditionChecklist.canonicalCondition('unknown old label'), 'Used - Good condition');
    });

    test('defect disclosure is required only for lower or non-working grades', () {
      expect(ConditionChecklist.requiresDefectDisclosure('Used - Fair condition'), isTrue);
      expect(ConditionChecklist.requiresDefectDisclosure('Needs repair'), isTrue);
      expect(ConditionChecklist.requiresDefectDisclosure('For parts / not working'), isTrue);
      expect(ConditionChecklist.requiresDefectDisclosure('Used - Good condition'), isFalse);
      expect(ConditionChecklist.requiresDefectDisclosure('New'), isFalse);
    });

    test('empty checks do not add a disclosure', () {
      expect(
        ConditionChecklist.disclosure([], languageCode: 'ar'),
        isEmpty,
      );
    });
  });
}
