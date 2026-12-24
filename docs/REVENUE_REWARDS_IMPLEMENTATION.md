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

## Household-funded convenience fees

The organiser chooses the type when scheduling a pickup. One society booking
has one organiser, one collection point, one combined weighing and one
confirmation. Geographic clusters and separate bookings never trigger group billing.

| For ₹300 of scrap | Individual | Society |
| --- | ---: | ---: |
| Gross scrap value | ₹300.00 | ₹300.00 |
| Household fee | ₹0.50 | ₹5.00 |
| Net paid to the organiser | ₹299.50 | ₹295.00 |
| Additional charge to trader or collector | ₹0.00 | ₹0.00 |
| Total cost to trader including funds forwarded | ₹300.00 | ₹300.00 |

The household reviews the fee before submission. At weighing, the backend
rounds the sum of the material lines once to the nearest paise, half up.
It waives the fee if gross value is at or below the quoted amount. A dispute
cancels the proposed deduction. The household confirms only after seeing the
gross, fee and net amounts. The gross amount stays available for analytics.

## Fee and reward timing

The Households `confirm_transaction` endpoint is the authoritative completion event. A successful status transition creates the fee assessment and confirmation reward event. Scrapping, assignment, weighing, cancellation, dispute and awaiting-confirmation states do not create fees or the Green Contributor reward.

The backend confirms ownership, the active collector and the linked trader
inside the MongoDB transaction. If the assignment for a positive quote becomes
invalid, confirmation rolls back for review. A legacy pickup without a quote
incurs no new fee. Ambiguous older ownership results in a zero-value
reconciliation record. Already posted fees and payments retain their history.

## Deployment and verification

Ship the API and Flutter client together. Old clients cannot create a new
booking until they send the accepted fee. The existing unique transaction and
assessment indexes remain in use. Old trader configuration entries remain
visible as history. The new default fees are independent of the old trader
price. Admin can update both amounts in Revenue Management. Adjustments only
apply to bookings accepted after the change.

To verify on a test database, record two separate ₹300 collections using the
two types above. Confirm each from the household account. Expect ₹5.50 withheld,
₹0 paid and ₹5.50 awaiting settlement before remittance. The trader screen
shows ₹0 as the trader fee. The admin screen splits assessed fees by type.
Dispute another collection and verify no change to these totals.

The e-waste Champion campaign is inactive and is not issued for image classification or questionnaire completion. It must be connected to a verified e-waste collection completion event later.

## Manual payments

The trader passes the withheld funds to ScrapWise. The settlement balance
tracks these remittances plus historical balances. The trader never pays a
new service fee. Only record a payment after receiving it outside the app.
The application does not transfer money or initiate a bank debit.

Payments are created by authorized Admins only. They require a non-empty unique reference, an amount within the Trader outstanding balance and a real payment date. Corrections use audited reversals; records are never silently edited or deleted.

## Simulated promotional credits

Reward credits are separate promotional ledger values. They have no cash value and cannot be withdrawn or transferred. Coupon redemptions are simulated ScrapWise service discounts and never alter scrap transaction totals or household payouts.
