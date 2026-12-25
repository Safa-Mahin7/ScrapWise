# Cloud Run staging release
The Dockerfile builds Flutter web and FastAPI into one Linux container, using CPU ML dependencies and the committed weights. API and website share the same origin. This configuration has not yet been built in Cloud Run; do not call it a verified deployment.

## Before provisioning
Use a founder-controlled Google Cloud project with an active billing account. Select Mumbai (asia-south1) if appropriate for the Atlas cluster. Compute is usage-based; Cloud Build, artifact storage, and network traffic can incur charges too. Set a budget alert. Do not assume that alerts stop charges.

Create a dedicated Atlas database for staging, a least-privilege database user, and configure authorized network access. Store the Atlas URI and a randomly generated OTP secret in Secret Manager, not source control. Restrict the service to authenticated IAM users for initial verification. Do not open public access until authentication, role provisioning and payments have been verified.

## Deploy
After creating the dedicated service account and granting secret access, from a clean checkout of integration/scrapwise-demo-final run (replace placeholders):
```sh
gcloud run deploy scrapwise-demo --source . --region asia-south1 \
  --cpu 2 --memory 8Gi --concurrency 4 --timeout 300 \
  --min-instances 0 --max-instances 1 --no-allow-unauthenticated \
  --service-account SERVICE_ACCOUNT_EMAIL \
  --set-secrets MONGODB_URI=ATLAS_URI_SECRET:1,AUTH_OTP_SECRET=OTP_SECRET:1 \
  --set-env-vars DATABASE_NAME=scrapwise_cloud_demo,SCRAPWISE_BOOKING_PAYMENT_MODE=disabled
```
Booking stays blocked until an authorized receiving UPI ID and manual verification are configured. This is intentional: no invented receipts, no repeat deductions and no legacy pricing in hosted mode. Never configure local OTP on this service. Configure a real SMS provider, Google OAuth client and allowed web origin, and separately set GOOGLE_WEB_CLIENT_ID and AUTH_GOOGLE_CLIENT_IDS to its public identifier. Then securely provision initial admin/trader/collector test accounts; never copy real user data from an existing database without consent. The current Windows-only bootstrap is not a production provisioning mechanism.

Use authenticated Cloud Run access (IAP for approved browser users, or an authenticated local proxy for developer testing). Check /health, /api/forecast, login and role authorization, complete collection and reward accounting with marked test transactions, and actual e-waste inference latency. Configure manual payment only after verifying the recipient and payment handling. Re-test after any config change.

A 2 vCPU/8 GiB single container is an initial staging choice, not a measured capacity guarantee. The first model inference can be slow; assess cold/warm timings before the demo. Use zero minimum instances to avoid unnecessary idle cost. The background reward outbox may not run promptly while request-based CPU is suspended; confirm immediate processing and plan a scheduled retry before a production launch.
