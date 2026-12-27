#!/usr/bin/env bash
# Writes shorebird.yaml and lists it as an asset, in CI only, for the Google
# Play edition. Neither is committed: the GitHub APK and local builds have no
# Shorebird in them. The release and patch workflows both run this, so the two
# builds see the same files.
set -euo pipefail

: "${SHOREBIRD_APP_ID:?SHOREBIRD_APP_ID is not set}"

printf 'app_id: %s\n' "${SHOREBIRD_APP_ID}" > shorebird.yaml

if ! grep -qE '^ +- shorebird\.yaml' pubspec.yaml; then
  sed -i.bak -E 's/^  assets:\r?$/  assets:\n    - shorebird.yaml/' pubspec.yaml
  rm -f pubspec.yaml.bak
fi

grep -qE '^ +- shorebird\.yaml' pubspec.yaml || {
  echo "::error::Could not add shorebird.yaml to the assets in pubspec.yaml."
  exit 1
}
