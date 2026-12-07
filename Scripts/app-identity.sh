#!/bin/bash
# Read the literal shared settings without evaluating configuration as shell code.
HUNCHEN_IDENTITY_CONFIG="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/Config/AppIdentity.xcconfig"
hunchen_setting() {
  awk -v key="$1" '$1 == key && $2 == "=" { sub(/^[^=]*=[[:space:]]*/, ""); sub(/[[:space:]]*$/, ""); print; exit }' "$HUNCHEN_IDENTITY_CONFIG"
}
APP_NAME="$(hunchen_setting HUNCHEN_APP_NAME)"
BUNDLE_ID="$(hunchen_setting HUNCHEN_BUNDLE_IDENTIFIER)"
DEV_BUNDLE_ID="$BUNDLE_ID.dev"
REPO="$(hunchen_setting HUNCHEN_REPOSITORY)"
DEVELOPER_NAME="$(hunchen_setting HUNCHEN_DEVELOPER_NAME)"
