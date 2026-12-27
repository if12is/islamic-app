#!/usr/bin/env bash
# Sends the Dart symbols of an obfuscated build to Crashlytics, so its stack
# traces are readable. Does nothing unless both the Firebase config and a
# service account key (FIREBASE_SERVICE_ACCOUNT_JSON) are present.
#
# Usage: upload_crash_symbols.sh <application id> <symbols directory>
set -euo pipefail

PACKAGE="$1"
SYMBOLS="$2"
CONFIG=android/app/google-services.json

if [ -z "${FIREBASE_SERVICE_ACCOUNT_JSON:-}" ] || [ ! -f "${CONFIG}" ]; then
  echo "Dart symbols not uploaded: Firebase is not set up for it."
  exit 0
fi

APP_ID="$(jq -r --arg p "${PACKAGE}" \
  '.client[].client_info
   | select(.android_client_info.package_name == $p) | .mobilesdk_app_id' \
  "${CONFIG}")"
if [ -z "${APP_ID}" ]; then
  echo "::warning::google-services.json has no app ${PACKAGE}."
  exit 0
fi

KEY="$(mktemp)"
trap 'rm -f "${KEY}"' EXIT
printf '%s' "${FIREBASE_SERVICE_ACCOUNT_JSON}" > "${KEY}"

GOOGLE_APPLICATION_CREDENTIALS="${KEY}" \
  npx --yes firebase-tools crashlytics:symbols:upload --app="${APP_ID}" "${SYMBOLS}"
