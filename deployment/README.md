# Cloud Run staging release
The Dockerfile builds Flutter web and FastAPI into one Linux container, using CPU ML dependencies and the committed weights. API and website share the same origin. This configuration has not yet been built in Cloud Run; do not call it a verified deployment.

## Before provisioning
Use a founder-controlled Google Cloud project with an active billing account. Select Mumbai (asia-south1) if appropriate for the Atlas cluster. Compute is usage-based; Cloud Build, artifact storage, and network traffic can incur charges too. Set a budget alert. Do not assume that alerts stop charges.

Create a dedicated Atlas database for staging, a least-privilege database user, and configure authorized network access. Store the Atlas URI and a randomly generated OTP secret in Secret Manager, not source control. Restrict the service to authenticated IAM users for initial verification. Do not open public access until authentication, role provisioning and payments have been verified.

## Private staging
Use a dedicated service account with read access to just the required secrets. Provision the database index using the existing dry run and explicit setup procedure. Confirm Cloud Run can reach Atlas. For static egress, provision a regional VPC subnet and Cloud NAT with an approved IP first and supply VPC_NETWORK and VPC_SUBNET. Never open Atlas to all addresses.

Set PROJECT_ID, RUNTIME_SA (service account email), GOOGLE_WEB_CLIENT_ID (public Web client), ATLAS_SECRET and OTP_SECRET. Secret references must be Secret Manager names with numeric versions, such as scrapwise-atlas:1. The OTP secret must be persistent and at least 32 characters. REGION defaults to asia-south1. The script sets both Google variables from one ID.

* For MSG91, set AUTH_SMS_PROVIDER=msg91, MSG91_KEY_SECRET and MSG91_TEMPLATE_SECRET to the approved secret references.
* For an HTTPS POST gateway, set AUTH_SMS_PROVIDER=http, SMS_URL_SECRET and SMS_TOKEN_SECRET to secret references.
* For an explicitly limited, private smoke test only, leave AUTH_SMS_PROVIDER unset and set PRIVATE_SMOKE_ONLY=1. Registration cannot work in that mode. Bookings remain disabled for all initial deployments.

Run `bash deployment/cloud_run.sh` from the reviewed, clean checkout to prepare the source locally. Only `bash deployment/cloud_run.sh --deploy` starts a billable deployment. It refuses to replace an existing service. It prints the private URL, then checks the database, Google client, Flutter entry point and forecast with the current gcloud identity. Add the actual application origin to the OAuth web client. For a subsequent check use `python3 deployment/smoke.py https://YOUR-SERVICE.run.app` with the expected GOOGLE_WEB_CLIENT_ID. Passing configuration checks does not prove SMS delivery or login. Verify both on an authorized device.

Booking stays blocked until an authorized receiving UPI ID and manual verification are configured. This is intentional: no invented receipts, no repeat deductions and no legacy pricing in hosted mode. Never configure local OTP on this service. Configure a real SMS provider, Google OAuth client and allowed web origin, and separately set GOOGLE_WEB_CLIENT_ID and AUTH_GOOGLE_CLIENT_IDS to its public identifier. Then securely provision initial admin/trader/collector test accounts; never copy real user data from an existing database without consent. The current Windows-only bootstrap is not a production provisioning mechanism.

Use authenticated Cloud Run access (IAP for approved browser users, or an authenticated local proxy for developer testing). Check /health, /api/forecast, login and role authorization, complete collection and reward accounting with marked test transactions, and actual e-waste inference latency. Configure manual payment only after verifying the recipient and payment handling. Re-test after any config change.

A 2 vCPU/8 GiB single container is an initial staging choice, not a measured capacity guarantee. The first model inference can be slow; assess cold/warm timings before the demo. Use zero minimum instances to avoid unnecessary idle cost. The background reward outbox may not run promptly while request-based CPU is suspended; confirm immediate processing and plan a scheduled retry before a production launch.
