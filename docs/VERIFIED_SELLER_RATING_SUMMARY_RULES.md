# Verified seller rating summary rules

- A seller rating is counted only after the existing completed-order verification trigger accepts it.
- The public summary is a distribution of verified star ratings only: 4–5 stars, 3 stars, and 1–2 stars.
- The summary is suppressed below five verified ratings. The storefront shows an explicit insufficient-sample state.
- The public projection contains no review text, reviewer ID, order ID, product ID, or contact information.
- The summary is deterministic aggregate arithmetic, not an AI-generated interpretation of review text. This avoids prompt injection, PII leakage, and unsupported claims.
- Each insert/update/delete on seller_ratings already triggers the private projection refresh; the migration extends that refresh to update the summary and sample count.
- Staging validation must create completed test orders and submit ratings through authenticated users. Verify counts 0, 1, 4, 5, 6; duplicate prevention; deletion/update recalculation; and public projection contains only the aggregate fields.
