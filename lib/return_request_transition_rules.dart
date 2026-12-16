/// Allowed support-side state transitions for buyer return requests.
/// The database RPC enforces the same transitions authoritatively.
bool canTransitionReturnRequest({
  required String currentStatus,
  required String nextStatus,
}) {
  return switch (currentStatus) {
    'received' => nextStatus == 'under_review',
    'under_review' => const {'approved', 'declined'}.contains(nextStatus),
    'approved' || 'declined' => nextStatus == 'closed',
    _ => false,
  };
}
