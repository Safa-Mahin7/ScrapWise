"""Read-only smoke checks using the operator's Cloud Run identity."""
import json
import os
import re
import subprocess
import sys
from urllib.request import HTTPRedirectHandler, Request, build_opener


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def check(fetch, client_id):
    health = fetch("/health")
    if (health.get("status"), health.get("mongodb"), health.get("database")) != (
        "healthy", "connected", "scrapwise_cloud_demo"
    ):
        raise RuntimeError("Unexpected database or health status")
    if not client_id or fetch("/api/config").get("google_web_client_id") != client_id:
        raise RuntimeError("Unexpected Google Web client")
    data = fetch("/api/forecast")
    if len(data["localities"]) != 12 or len(data["materials"]) != 12:
        raise RuntimeError("Incomplete forecast")
    if "flutter_bootstrap.js" not in fetch("/"):
        raise RuntimeError("Flutter entry point missing")


if __name__ == "__main__":
    base = sys.argv[1]
    if not re.fullmatch(r"https://[a-z0-9.-]+\.run\.app", base):
        raise ValueError("Expected a Cloud Run service URL")
    token = subprocess.check_output(["gcloud", "auth", "print-identity-token"], text=True).strip()
    opener = build_opener(NoRedirect())

    def fetch(path):
        req = Request(base + path, headers={"Authorization": "Bearer " + token})
        with opener.open(req, timeout=60) as response:
            return response.read().decode() if path == "/" else json.load(response)

    check(fetch, os.environ["GOOGLE_WEB_CLIENT_ID"])
    print("Atlas health, OAuth configuration, forecast and Flutter entry point verified.")
