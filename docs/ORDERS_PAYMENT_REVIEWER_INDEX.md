## Payment reviewer foreign-key index

The live schema has `orders_payment_reviewed_by_fkey` referencing `auth.users(id)` with `ON DELETE SET NULL`. The `orders` table had no index beginning with `payment_reviewed_by`. The migration adds a partial B-tree index for non-null reviewer IDs. It does not change order visibility or payment authorization. Validate with the payment-review dashboard query plan and rerun the Supabase performance advisor after applying in staging.
