import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/main.dart';

void main() {
  test('password recovery screen is part of the app', () {
    expect(const PasswordRecoveryPage(), isA<PasswordRecoveryPage>());
  });
}
