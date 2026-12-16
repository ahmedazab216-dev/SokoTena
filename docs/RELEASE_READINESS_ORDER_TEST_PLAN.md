# SokoLink release-readiness test plan

This plan is for a staging environment or two Android devices using separate buyer and approved-seller accounts. Do not test by sending money to a personal account or by using invented payment references.

## Preconditions

1. Review and explicitly approve the draft migrations:
   - `202612170012_buyer_order_cancellation_and_returns.sql`
   - `202612170017_order_lifecycle_and_realtime.sql`
2. Apply them to the intended test project only, then verify the RPCs and Realtime publication membership.
3. Use a real active product owned by the seller account.
4. Confirm that the seller's `profiles.role` is `seller`; account_type alone is not seller authorization.
5. Keep the buyer and seller signed in on separate Android devices.

## Payment method test matrix

Run the same checkout test independently for each method:

| Method | Checkout selection | Required reference | Expected database result |
|---|---|---|---|
| NMB Bank | nmb_bank | Actual bank transaction reference | Order created; payment_status=pending_review |
| Vodacom Lipa | vodacom_lipa | Actual M-Pesa transaction reference | Order created; payment_status=pending_review |
| Mixx by Yas | mixx_by_yas | Actual Mixx transaction reference | Order created; payment_status=pending_review |

For each test:
1. Buyer selects an online product and chooses the payment method.
2. Buyer completes the payment through the official business payment channel.
3. Buyer enters the exact transaction reference and submits once.
4. Confirm one order and its order_items are created; check the selected payment_method and pending_review state.
5. Confirm the order appears in the buyer's My Orders screen and the seller's Customer Orders screen.
6. An authorized operator verifies the payment independently and marks it paid using the approved payment-review workflow.
7. Confirm seller fulfillment actions become available only after payment_status=paid.

Do not mark a payment paid based only on a customer-entered reference.

## Order lifecycle test

1. Buyer submits a valid order; both devices show the initial status.
2. Seller confirms the paid order. Both devices should show CONFIRMED without manually reopening the details screen.
3. Seller marks it PREPARING. Both devices update.
4. Seller marks it OUT FOR DELIVERY. Both devices update.
5. Buyer physically receives and checks the goods, then taps “I received the order”.
6. Verify the order becomes COMPLETED on both devices.
7. Verify the completion-side commission/notification triggers run once and do not duplicate records.

## Cancellation and return tests

1. Create an unpaid/pending order and cancel it from buyer order details; expect status=cancelled.
2. Try cancelling after payment is pending_review or paid; the RPC must reject and instruct the buyer to contact support.
3. Try cancelling after preparing/out_for_delivery/completed; the RPC must reject.
4. On a completed order, submit a return reason of at least 10 characters; expect one open return request.
5. Submit a second open request for the same order; expect rejection.
6. Have an authorized support account review the request; verify status, reviewer and timestamp.
7. Verify no automatic payment refund or transfer occurs.

## Seller application test

1. A customer submits a seller request.
2. Customer opens “View seller request status”; it should show Awaiting review.
3. Admin rejects it; refresh the page and verify Not approved plus any admin note.
4. Submit a new test account request and approve it.
5. Verify the approval trigger changes profiles.role to seller.
6. Sign out and sign in again; verify the seller account and Customer Orders controls appear.
7. Verify changing account_type alone never grants seller permissions.

## Evidence to capture

For each test, record order number, payment method, masked transaction reference, before/after status, timestamps, and screenshots from both devices. Never capture passwords, access tokens, or full bank/card credentials.

## Current execution status

Code review and draft implementation only. No live migrations have been applied, no real payments have been initiated, and no two-device test has been performed in this session.
