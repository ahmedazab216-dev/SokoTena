# Seller Accounts, Points, and Buyer Protection

**Status:** Product-approved design; implementation proposal only.  
**Currency and market:** Tanzania, TZS.

## 1. Non-negotiable boundaries

- SokoLink does not receive, hold, escrow, freeze, transfer, refund, or issue electronic money in this phase.
- Seller amounts shown in the app are records of order/payment declarations, not funds held by SokoLink and not proof that money has been received.
- No automatic mobile-money or bank integration is assumed. Manual payment references are unverified until an authorized review process actually verifies them.
- Cash on delivery remains disabled.
- Do not describe an order as paid, protected by a hold, or refundable merely because a user entered a payment reference or tapped a button.
- Any future actual custody, split settlement, payout, refund, or payment hold requires a separately approved compliant payment-provider arrangement and legal review.
- Do not apply this document as a production database migration. Any schema implementation must be reviewed, tested in staging, and separately approved.

## 2. Seller dashboard

Provide a seller account area with sales and order counts, pending order value, recorded seller proceeds after buyer confirmation, payment declaration/verification state, reward points and points history, completed/cancelled/returned/disputed order history, and a clear activity timeline.

Avoid labels such as **Wallet**, **Cash balance**, **Withdraw now**, or **Funds held by SokoLink** in this phase. Preferred labels:
- **Pending order value** — order value while delivery/receipt is not confirmed.
- **Recorded seller proceeds** — an accounting record after buyer confirmation, subject to the displayed payment-verification state.
- **Points** — non-cash reward points with no cash-out promise.

## 3. Buyer-protection order flow

1. Buyer places an order. The order is recorded as pending and the app shows configured payment instructions.
2. Before the buyer or seller proceeds to payment details or marks a transfer, show the off-platform payment warning in Section 5.
3. If the parties report that payment was made, record who made the declaration, when, the selected method, and an optional non-sensitive transaction reference. A declaration is not gateway verification.
4. Seller updates fulfilment status and provides delivery/collection information through the app.
5. Buyer can confirm receipt, report non-delivery, report an item materially different from its listing, or open a protection case before confirming receipt.
6. A protection case changes the order to a review/dispute state and prevents the app from marking the order as buyer-confirmed while the case is open.
7. When the buyer confirms receipt, record the confirmation event and update the seller's recorded proceeds. This changes the app's record only; it does not move or release money.
8. If the buyer does not respond, do not silently auto-confirm in the first implementation. Escalation or timeout rules require a separately approved policy.
9. Admin/support decisions must be recorded with actor, timestamp, reason, and outcome. An admin decision in SokoLink does not itself reverse an external transfer.

## 4. Protection cases

Minimum categories: item not received; item materially different from description; item damaged on arrival; payment/transaction disagreement; other order problem.

A case should store the order, reporter, category, description, evidence references (using private storage and participant-scoped access), status, assigned reviewer, timestamps, decision, and resolution notes.

Suggested lifecycle:
- open
- under_review
- waiting_for_buyer
- waiting_for_seller
- resolved_buyer
- resolved_seller
- closed_no_action

Do not delete case history. Restrict evidence access to the buyer, relevant seller, and authorized support/admin roles. Avoid collecting card details, PINs, passwords, or mobile-money secret codes.

## 5. Off-platform payment warning

Show this warning to both buyer and seller before they exchange payment details or declare a transfer:

> **For your protection:** We recommend keeping communication and payment within the payment methods officially supported in SokoLink. Avoid sending money outside the app. If you and the other party choose to complete payment outside SokoLink, that is your decision; however, SokoLink may not be able to verify the payment, recover the money, or provide transaction protection for an off-platform payment.

Requirements:
- The warning informs; it does not block the user from continuing.
- Provide **I understand and want to continue** and **Go back** actions.
- Record only warning version, user ID, order ID (if available), and acknowledgement timestamp. Do not collect payment credentials.
- Show the warning to each party independently; one party's acknowledgement does not stand in for the other's.
- The warning is not a waiver of non-excludable consumer rights or SokoLink's own legal obligations.
- For an off-platform transaction, label payment state **Reported by user — not verified by SokoLink**.

## 6. Points system

Points are non-cash loyalty/reputation points, not TZS, stored value, or a payout entitlement.

Potential earning events (final values require a separate product decision): successful completed sale; accurate listing with required photos; buyer feedback after a completed order; positive dispute-free transaction history, subject to anti-abuse checks.

Safeguards:
- No points for self-purchases, duplicate/fraudulent orders, cancelled/refunded orders, or manipulated ratings.
- Use an append-only points ledger with event type, points delta, source order/listing, reason, timestamp, and reversal reference.
- Reverse points when the qualifying order is reversed or found fraudulent.
- Do not promise cash conversion, mobile-money withdrawal, or guaranteed ranking benefits.
- Do not decide point amounts or redemption rewards in this implementation proposal.

## 7. Proposed data model (not yet implemented)

Reuse existing orders, order_items, profiles, and seller_commissions where appropriate. Do not create a second conflicting commission system.

Potential additions, subject to schema review:
- order_payment_declarations: order, declaring user, method, optional reference, declared amount, declared timestamp, verification state, reviewer and review timestamp. This records declarations; it does not prove settlement.
- order_receipt_confirmations: order, buyer, confirmation timestamp, confirmation source, and immutable event metadata.
- order_protection_cases: order, reporter, category, details, status, assigned reviewer, decision, and timestamps.
- seller_points_ledger: seller, signed points delta, event type, source reference, reason, reversal reference, and timestamp.
- seller_activity_events (only if existing order/event history cannot provide a reliable timeline): actor, event, entity, safe metadata, timestamp.
- payment_warning_acknowledgements: user, order, warning version, acknowledgement timestamp.

Security requirements:
- Enable RLS on every exposed table.
- Buyer and seller may read only records belonging to their own order; support/admin access must use trusted role checks from protected profile/app metadata, never user-editable metadata.
- Clients must not directly create arbitrary verified-payment, buyer-confirmation, points-award, or admin-resolution records.
- Use narrowly scoped server/database operations with explicit auth.uid() ownership/participant checks, fixed search_path for any necessary SECURITY DEFINER routine, and explicit EXECUTE grants.
- Make state transitions idempotent and enforce one confirmation per order and one points event per qualifying source event.
- Keep an immutable audit trail; corrections are compensating events, not silent edits/deletes.
- Index order, buyer, seller, status, and created timestamp columns used by RLS and dashboard queries.

## 8. Required acceptance tests before implementation

- Buyer cannot view another buyer's order, payment declaration, protection case, or evidence.
- Seller can see only their own order items and related seller-side records.
- Neither buyer nor seller can mark a payment as gateway-verified.
- A payment reference alone never changes payment status to verified or completed.
- Buyer confirmation is permitted only for the buyer on the order and is idempotent.
- A case can be opened by an order participant and is visible only to participants and authorized reviewers.
- An open case prevents buyer confirmation until the case is resolved according to the approved policy.
- Points cannot be self-awarded or duplicated; reversals are recorded.
- Warning acknowledgement is stored separately for each party and does not block off-platform choice.
- No feature implies that SokoLink has custody of funds or can freeze/release an external payment.

## 9. Decisions still intentionally open

- Point values, tiers, and any non-cash redemption catalogue.
- Exact evidence and response deadlines for disputes.
- Whether an admin may close a case without buyer/seller agreement, and the appeal path.
- How the app labels payment records for each current manual payment method.
- Any future payment-provider integration or legally approved fund-hold arrangement.

These decisions must be approved before implementing business rules that depend on them.
