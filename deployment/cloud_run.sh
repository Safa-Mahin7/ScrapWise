#!/usr/bin/env bash
# Create a private staging service. Only upload the committed Docker inputs.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
: "${PROJECT_ID:?Set the Google Cloud project ID}"
: "${RUNTIME_SA:?Set the dedicated service account email}"
: "${GOOGLE_WEB_CLIENT_ID:?Set the public OAuth web client ID}"
: "${ATLAS_SECRET:?Set Secret Manager name:version for the Atlas URI}"
: "${OTP_SECRET:?Set Secret Manager name:version for the persistent OTP key}"
region="${REGION:-asia-south1}"
service=scrapwise-demo
[[ "$GOOGLE_WEB_CLIENT_ID" =~ ^[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$ ]] || exit 2
[[ "$PROJECT_ID" =~ ^[a-z][a-z0-9-]+$ && "$RUNTIME_SA" == *@"$PROJECT_ID".iam.gserviceaccount.com ]] || exit 2
check_ref() {
  [[ "$1" =~ ^[a-zA-Z0-9_-]+:[1-9][0-9]*$ ]] || { echo "Use a Secret Manager name and numeric version." >&2; exit 2; }
}
check_ref "$ATLAS_SECRET"
check_ref "$OTP_SECRET"
secrets="MONGODB_URI=$ATLAS_SECRET,AUTH_OTP_SECRET=$OTP_SECRET"
settings="DATABASE_NAME=scrapwise_cloud_demo,SCRAPWISE_BOOKING_PAYMENT_MODE=disabled,GOOGLE_WEB_CLIENT_ID=$GOOGLE_WEB_CLIENT_ID,AUTH_GOOGLE_CLIENT_IDS=$GOOGLE_WEB_CLIENT_ID"
case "${AUTH_SMS_PROVIDER:-}" in
  msg91)
    check_ref "${MSG91_KEY_SECRET:?Missing MSG91 key reference}"
    check_ref "${MSG91_TEMPLATE_SECRET:?Missing approved template reference}"
    secrets+=",AUTH_SMS_MSG91_AUTH_KEY=$MSG91_KEY_SECRET,AUTH_SMS_MSG91_TEMPLATE_ID=$MSG91_TEMPLATE_SECRET"
    settings+=",AUTH_SMS_PROVIDER=msg91,SCRAPWISE_REQUIRE_AUTH_CONFIG=1";;
  http)
    check_ref "${SMS_URL_SECRET:?Missing SMS gateway URL reference}"
    check_ref "${SMS_TOKEN_SECRET:?Missing SMS gateway token reference}"
    secrets+=",AUTH_SMS_HTTP_URL=$SMS_URL_SECRET,AUTH_SMS_HTTP_TOKEN=$SMS_TOKEN_SECRET"
    settings+=",AUTH_SMS_PROVIDER=http,SCRAPWISE_REQUIRE_AUTH_CONFIG=1";;
  "")
    [[ "${PRIVATE_SMOKE_ONLY:-}" == 1 ]] || { echo "Missing SMS settings. No deployment started." >&2; exit 2; }
    echo "Private smoke test only. New registrations and bookings unavailable.";;
  *) echo "Unsupported hosted SMS provider." >&2; exit 2;;
esac
network=()
if [[ -n "${VPC_NETWORK:-}" || -n "${VPC_SUBNET:-}" ]]; then
  network=(--network "${VPC_NETWORK:?}" --subnet "${VPC_SUBNET:?}" --vpc-egress all-traffic)
fi
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Deploy from a clean checkout of the reviewed commit." >&2
  exit 2
fi
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
git archive HEAD Dockerfile .dockerignore requirements-deploy.txt pubspec.yaml pubspec.lock l10n.yaml lib assets web backend/app backend/scripts ml/ewaste_classification/device_classifier ml/ewaste_classification/models ml/scrap_forecasting/evaluation ml/scrap_forecasting/data/raw ml/scrap_forecasting/data/synthetic runs yolov8n.pt | tar -xf - -C "$stage"
echo "Prepared $(git rev-parse --short HEAD) for private staging in $PROJECT_ID / $region"
[[ "${1:-}" == "--deploy" ]] || exit 0
common=(--project "$PROJECT_ID" --region "$region")
existing=$(gcloud run services list "${common[@]}" --format='value(metadata.name)')
if grep -Fxq "$service" <<< "$existing"; then
  echo "Existing service detected. Review its settings before updating." >&2
  exit 2
fi
gcloud run deploy "$service" "${common[@]}" --source "$stage" --no-allow-unauthenticated \
  --cpu 2 --memory 8Gi --timeout 300 --concurrency 4 --min-instances 0 --max-instances 1 \
  --service-account "$RUNTIME_SA" --set-secrets "$secrets" --set-env-vars "$settings" "${network[@]}"
url=$(gcloud run services describe "$service" "${common[@]}" --format='value(status.url)')
[[ "$url" =~ ^https://[a-z0-9.-]+\.run\.app$ ]] || exit 1
echo "Private service: $url"
python3 deployment/smoke.py "$url"
