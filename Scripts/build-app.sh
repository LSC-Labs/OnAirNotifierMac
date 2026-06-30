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
swift "Scripts/generate-icon.swift" "${ICONSET_DIR}"
iconutil -c icns "${ICONSET_DIR}" -o "${ICON_FILE}"

rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"
cp ".build/arm64-apple-macosx/release/OnAirNotifierMac" "${MACOS_DIR}/OnAirNotifierMac"
cp "Info.plist" "${CONTENTS_DIR}/Info.plist"
cp "${ICON_FILE}" "${RESOURCES_DIR}/AppIcon.icns"
codesign --force --deep --sign - "${APP_DIR}"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "${LSREGISTER}" ]]; then
    "${LSREGISTER}" -f "${APP_DIR}"
fi

echo "App bundle created at: ${APP_DIR}"
