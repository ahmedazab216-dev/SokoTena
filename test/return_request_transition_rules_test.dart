import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/return_request_transition_rules.dart';

void main() {
  group('return request review transitions', () {
    test('received can only move to under review', () {
      expect(canTransitionReturnRequest(currentStatus: 'received', nextStatus: 'under_review'), isTrue);
      expect(canTransitionReturnRequest(currentStatus: 'received', nextStatus: 'approved'), isFalse);
      expect(canTransitionReturnRequest(currentStatus: 'received', nextStatus: 'closed'), isFalse);
    });

    test('under review can be approved or declined', () {
      expect(canTransitionReturnRequest(currentStatus: 'under_review', nextStatus: 'approved'), isTrue);
      expect(canTransitionReturnRequest(currentStatus: 'under_review', nextStatus: 'declined'), isTrue);
      expect(canTransitionReturnRequest(currentStatus: 'under_review', nextStatus: 'closed'), isFalse);
    });

    test('decided requests can only be closed', () {
      for (final status in ['approved', 'declined']) {
        expect(canTransitionReturnRequest(currentStatus: status, nextStatus: 'closed'), isTrue);
        expect(canTransitionReturnRequest(currentStatus: status, nextStatus: 'under_review'), isFalse);
        expect(canTransitionReturnRequest(currentStatus: status, nextStatus: 'approved'), isFalse);
      }
    });

    test('closed and unknown states are terminal', () {
      expect(canTransitionReturnRequest(currentStatus: 'closed', nextStatus: 'under_review'), isFalse);
      expect(canTransitionReturnRequest(currentStatus: 'unknown', nextStatus: 'closed'), isFalse);
    });
  });
}
