#!/usr/bin/env bash
# Packages the built app bundle (Scripts/build-app.sh) as .zip and .dmg for distribution.
# Output: .build/dist/OnAirNotifier.zip and .build/dist/OnAirNotifier.dmg
# The file names stay the same for every version, so
# https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest/download/OnAirNotifier.dmg always works.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
APP_NAME="OnAir Notifier"
APP_DIR="${PROJECT_DIR}/.build/${APP_NAME}.app"
DIST_DIR="${PROJECT_DIR}/.build/dist"
STAGING_DIR="${PROJECT_DIR}/.build/dmg-staging"
ZIP_FILE="${DIST_DIR}/OnAirNotifier.zip"
DMG_FILE="${DIST_DIR}/OnAirNotifier.dmg"

if [[ ! -d "${APP_DIR}" ]]; then
    echo "App bundle not found: ${APP_DIR} - run Scripts/build-app.sh first." >&2
    exit 1
fi

codesign --verify --deep --strict "${APP_DIR}"
mkdir -p "${DIST_DIR}"
rm -f "${ZIP_FILE}" "${DMG_FILE}"

# ZIP: ditto keeps the bundle structure, symlinks and code signature intact (plain `zip` does not).
ditto -c -k --sequesterRsrc --keepParent "${APP_DIR}" "${ZIP_FILE}"

# DMG: the app next to an /Applications shortcut, so users can install by dragging.
rm -rf "${STAGING_DIR}"
mkdir -p "${STAGING_DIR}"
ditto "${APP_DIR}" "${STAGING_DIR}/${APP_NAME}.app"
ln -s /Applications "${STAGING_DIR}/Applications"
hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "${STAGING_DIR}" \
    -fs HFS+ \
    -format UDZO \
    -ov \
    "${DMG_FILE}" >/dev/null
rm -rf "${STAGING_DIR}"
hdiutil verify "${DMG_FILE}" >/dev/null

# Same ad-hoc signature as the app; replaced by a Developer ID signature once one is available.
codesign --force --sign - "${DMG_FILE}"

echo "Packages created:"
ls -lh "${ZIP_FILE}" "${DMG_FILE}"
