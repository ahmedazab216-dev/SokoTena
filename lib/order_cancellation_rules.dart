/// Shared buyer-side order eligibility rules.
///
/// Keep these rules aligned with the database RPCs in the buyer cancellation
/// and returns migration. This is UI eligibility only; the database remains
/// the final authority for every state change.
bool isBuyerOrderCancellationEligible({
  required String status,
  required String paymentStatus,
}) {
  return const {'pending', 'confirmed'}.contains(status) &&
      const {'pending', 'failed'}.contains(paymentStatus);
}

bool isBuyerOrderReturnEligible(String status) => status == 'completed';
