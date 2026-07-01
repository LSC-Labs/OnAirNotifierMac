#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
APP_DIR="${PROJECT_DIR}/.build/OnAir Notifier.app"
CONTENTS_DIR="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
ICONSET_DIR="${PROJECT_DIR}/Assets/AppIcon.iconset"
ICON_FILE="${PROJECT_DIR}/Assets/AppIcon.icns"

cd "${PROJECT_DIR}"
DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}" \
CLANG_MODULE_CACHE_PATH="${PROJECT_DIR}/.build/module-cache" \
swift build -c release --arch arm64

#region Icon Generation
# TODO: generate the icons into the final folder 
swift "Scripts/generate-icon.swift" "${ICONSET_DIR}"
iconutil -c icns "${ICONSET_DIR}" -o "${ICON_FILE}"

# Moving icon files to the correct location for macOS app bundle
# Master of Icons is Assets/AppIcon.iconset
mkdir -p Assets.xcassets/AppIcon.appiconset
cp Assets/AppIcon.iconset/*.png Assets.xcassets/AppIcon.appiconset/
#endregion


rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"
cp ".build/arm64-apple-macosx/release/OnAirNotifierMac" "${MACOS_DIR}/OnAirNotifierMac"
cp "Info.plist" "${CONTENTS_DIR}/Info.plist"
cp "${ICON_FILE}" "${RESOURCES_DIR}/AppIcon.icns"

# START: Chat GPT Empfehlungen zur Icon erstellung...
# Check if ok with ls "${APP_DIR}/Contents/Resources/Assets.car"
xcrun actool "Assets.xcassets" \
  --compile "${RESOURCES_DIR}" \
  --platform macosx \
  --minimum-deployment-target 13.0 \
  --app-icon AppIcon \
  --output-partial-info-plist "${CONTENTS_DIR}/AppIcon-PartialInfo.plist"
# END: Chat GPT Empfehlungen zur Icon erstellung...

codesign --force --deep --sign - "${APP_DIR}"
touch "${APP_DIR}"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "${LSREGISTER}" ]]; then
    "${LSREGISTER}" -f "${APP_DIR}"
fi

echo "App bundle created at: ${APP_DIR}"
killall NotificationCenter

open "${APP_DIR}"
