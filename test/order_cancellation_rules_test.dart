import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/order_cancellation_rules.dart';

void main() {
  group('buyer order cancellation eligibility', () {
    test('allows pending and confirmed orders with unsubmitted payment', () {
      expect(isBuyerOrderCancellationEligible(
        status: 'pending', paymentStatus: 'pending'), isTrue);
      expect(isBuyerOrderCancellationEligible(
        status: 'confirmed', paymentStatus: 'failed'), isTrue);
    });

    test('blocks orders whose payment is awaiting manual review or paid', () {
      expect(isBuyerOrderCancellationEligible(
        status: 'pending', paymentStatus: 'pending_review'), isFalse);
      expect(isBuyerOrderCancellationEligible(
        status: 'confirmed', paymentStatus: 'paid'), isFalse);
    });

    test('blocks orders already being prepared or completed', () {
      expect(isBuyerOrderCancellationEligible(
        status: 'preparing', paymentStatus: 'pending'), isFalse);
      expect(isBuyerOrderCancellationEligible(
        status: 'completed', paymentStatus: 'pending'), isFalse);
    });

    test('blocks unknown and missing payment states', () {
      expect(isBuyerOrderCancellationEligible(
        status: 'pending', paymentStatus: ''), isFalse);
      expect(isBuyerOrderCancellationEligible(
        status: 'awaiting_payment', paymentStatus: 'pending'), isFalse);
    });
  });

  group('buyer return eligibility', () {
    test('allows return requests only for completed orders', () {
      expect(isBuyerOrderReturnEligible('completed'), isTrue);
      expect(isBuyerOrderReturnEligible('pending'), isFalse);
      expect(isBuyerOrderReturnEligible('cancelled'), isFalse);
      expect(isBuyerOrderReturnEligible('returned'), isFalse);
    });
  });
}
