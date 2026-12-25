# ScrapWise demo integration handoff

## Payment choice
A separate booking fee is the founder's intended model. The collection payout is the entire agreed scrap value. Set the backend environment explicitly:

* `SCRAPWISE_BOOKING_PAYMENT_MODE=demo`: only permitted with the designated Windows development test URI/database. Admin Revenue Management verifies a demo booking; no money is transferred and this amount is excluded from genuine paid revenue.
* `SCRAPWISE_BOOKING_PAYMENT_MODE=manual` and `SCRAPWISE_BOOKING_UPI_ID=<verified receiving UPI ID>`: household pays the exact fee in an external UPI app. Admin compares the received bank payment, amount, request ID and reference, then verifies. This is manual verification, not a payment gateway. Never confirm an unreceived payment. No claims of automatic settlement.
* Unset mode retains the legacy deduction flow for backwards compatibility. Do not deploy that mode if separate booking payments are the intended policy. Existing bookings retain their accepted fee rules. Do not change their balance or charge twice.

New separate-fee pickups stay awaiting fee verification until a permitted admin verifies payment. They are excluded from trader eligibility and clustering until pending. The payment reference is unique within direct booking payments. No extra deduction after collection; rewards are handled separately. Legacy trader settlement records remain readable. Refund handling and real gateway integration are not yet implemented; a public commercial rollout requires these policies and a verified payment recipient. A demo must not represent verified test amounts as genuine revenue.

## Models and known gaps
The six original trained E-waste weight files from feature/ewaste-ml are referenced in the integrated tree. Classifier scores are uncalibrated; ambiguous devices can be selected manually. Phone segmentation marks image pixels and is not damage severity. Recommendations derive from reported conditions, not image-only diagnoses. Camera and upload are retained. No labeled training dataset or independent validation photos were available for retraining or a defensible accuracy claim.

The exact uploaded V2 CSV is in the release branch: 144 rows, 12 synthetic DEMO_AREA localities and 12 materials, covering December 28, 2026 to January 3, 2027. This is a synthetic prototype, not observed Ballari demand. The trained forecasting weights and V2 validation metrics are still not available in the release; the API serves the existing precomputed forecast and must not claim a new training run.

## Validation
Python compilation, six pure fee tests, and a direct sklearn DBSCAN regression using five synthetic requests passed in the review workspace: two nearby compatible pending points formed a cluster; distant and different-slot points were noise; unpaid request excluded. Earlier laptop runs reported 131 backend offline, 18 MongoDB and 127 Flutter tests passed before the latest changes. Run all suites again with the latest branch. No actual live payment, full retraining, Mongo integration test of the new payment flow, or hosted deployment has been verified here.

## Deployment prerequisites
Use MongoDB Atlas via environment secrets, a verified payment recipient, production SMS provider and OTP settings, Google OAuth origins and API base URL, HTTPS, an appropriately sized CPU/RAM host for TensorFlow/PyTorch, and production CORS. Never enable local OTP in a public environment. Test the complete booking-to-revenue path in a disposable database. Do not expose test credentials, OTP logs, bank details or Mongo URI.
