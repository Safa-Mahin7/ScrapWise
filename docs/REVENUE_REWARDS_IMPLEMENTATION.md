# Revenue and Rewards Implementation

## Collections

- `platform_fee_configs`: versioned ₹ platform fee configuration and audit metadata.
- `platform_fee_assessments`: one assessment per confirmed collection transaction.
- `platform_fee_payments`: immutable manual payment records; reversals are recorded on the original record.
- `reward_campaigns`: backend-managed household reward campaigns.
- `household_reward_wallets`: simulated household promotional credit balances.
- `household_reward_ledger`: unique credit and redemption ledger entries.
- `issued_coupons`: coupon code configuration and usage counters.
- `coupon_redemptions`: separately identified coupon redemption records.
- `reward_events`: durable outbox events for reward issuance.

## Fee and reward timing

The Households `confirm_transaction` endpoint is the authoritative completion event. A successful status transition creates the fee assessment and confirmation reward event. Scrapping, assignment, weighing, cancellation, dispute and awaiting-confirmation states do not create fees or the Green Contributor reward.

Platform fees are assessed only when pickup assignment evidence validates an active Trader and Collector relationship. Ambiguous legacy ownership creates a reconciliation record instead of an automatic fee.

The e-waste Champion campaign is inactive and is not issued for image classification or questionnaire completion. It must be connected to a verified e-waste collection completion event later.

## Manual payments

Payments are created by authorized Admins only. They require a non-empty unique reference, an amount within the Trader outstanding balance and a real payment date. Corrections use audited reversals; records are never silently edited or deleted.

## Simulated promotional credits

Reward credits are separate promotional ledger values. They have no cash value and cannot be withdrawn or transferred. Coupon redemptions are simulated ScrapWise service discounts and never alter scrap transaction totals or household payouts.
