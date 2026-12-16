import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/account_types.dart';

void main() {
  group('SokoAccountType', () {
    test('round-trips the five stable storage values', () {
      for (final type in SokoAccountType.values) {
        expect(SokoAccountTypeValues.fromStorageValue(type.storageValue), type);
      }
      expect(SokoAccountTypeValues.fromStorageValue('admin'), isNull);
      expect(SokoAccountTypeValues.fromStorageValue(null), isNull);
    });
  });

  testWidgets('shows five account choices and seller permission disclosure', (tester) async {
    var selected = SokoAccountType.individual;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => AccountTypeSelector(
            value: selected,
            onChanged: (value) => setState(() => selected = value),
          ),
        ),
      ),
    ));

    expect(find.text('Individual'), findsOneWidget);
    expect(find.text('Individual seller'), findsOneWidget);
    expect(find.text('Shop / Business'), findsOneWidget);
    expect(find.text('Wholesale buyer'), findsOneWidget);
    expect(find.text('Wholesale seller'), findsOneWidget);
    expect(find.textContaining('does not grant seller access'), findsOneWidget);

    await tester.tap(find.text('Wholesale seller'));
    await tester.pumpAndSettle();
    expect(selected, SokoAccountType.wholesaleSeller);
  });

  testWidgets('localizes Swahili and French account types', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: AccountTypeSelector(
          value: SokoAccountType.individual,
          onChanged: _ignoreSelection,
          languageCode: 'sw',
        ),
      ),
    ));
    expect(find.text('Mtu binafsi'), findsOneWidget);
    expect(find.text('Muuzaji wa jumla'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: AccountTypeSelector(
          value: SokoAccountType.individual,
          onChanged: _ignoreSelection,
          languageCode: 'fr',
        ),
      ),
    ));
    expect(find.text('Particulier'), findsOneWidget);
    expect(find.text('Vendeur en gros'), findsOneWidget);
  });

  testWidgets('renders Arabic labels and right-to-left direction', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AccountTypeSelector(
          value: SokoAccountType.individual,
          onChanged: _ignoreSelection,
          languageCode: 'ar',
        ),
      ),
    ));

    expect(find.text('حساب فردي'), findsOneWidget);
    expect(find.text('تاجر جملة'), findsOneWidget);
    final direction = tester.widget<Directionality>(find.byType(Directionality).last);
    expect(direction.textDirection, TextDirection.rtl);
  });
}

void _ignoreSelection(SokoAccountType _) {}
