#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-1.0.0}"
APP_NAME="ClipV"
BUNDLE_ID="com.vaibhav.ClipV"
DIST_DIR="dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
DMG_PATH="${DIST_DIR}/${APP_NAME}-${VERSION}-macos.dmg"
ZIP_PATH="${DIST_DIR}/${APP_NAME}-${VERSION}-macos.zip"
ICON_PATH="build-assets/${APP_NAME}.icns"

echo "▸ Generating app icon..."
swift scripts/generate_icon.swift "${ICON_PATH}"

SWIFT_BUILD_FLAGS=(-c release)
if [[ "${SWIFT_DISABLE_SANDBOX:-0}" == "1" ]]; then
    SWIFT_BUILD_FLAGS+=(--disable-sandbox)
fi

echo "▸ Building release binary (${APP_NAME} v${VERSION})..."
if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    swift build "${SWIFT_BUILD_FLAGS[@]}" --arch arm64 --arch x86_64
    BINARY_PATH="$(swift build "${SWIFT_BUILD_FLAGS[@]}" --arch arm64 --arch x86_64 --show-bin-path)/${APP_NAME}"
else
    swift build "${SWIFT_BUILD_FLAGS[@]}"
    BINARY_PATH="$(swift build "${SWIFT_BUILD_FLAGS[@]}" --show-bin-path)/${APP_NAME}"
fi

echo "▸ Assembling ${APP_BUNDLE}..."
rm -rf "${DIST_DIR}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"

cp "${BINARY_PATH}" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
cp "${ICON_PATH}" "${APP_BUNDLE}/Contents/Resources/${APP_NAME}.icns"

cat > "${APP_BUNDLE}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSSupportsAutomaticTermination</key>
    <false/>
</dict>
</plist>
EOF

echo "▸ Ad-hoc signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "▸ Creating ${ZIP_PATH}..."
ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"

echo "▸ Creating ${DMG_PATH}..."
DMG_STAGING="${DIST_DIR}/dmg-staging"
rm -rf "${DMG_STAGING}"
mkdir -p "${DMG_STAGING}"
cp -R "${APP_BUNDLE}" "${DMG_STAGING}/"
ln -s /Applications "${DMG_STAGING}/Applications"

hdiutil create \
    -volname "${APP_NAME} ${VERSION}" \
    -srcfolder "${DMG_STAGING}" \
    -ov \
    -format UDZO \
    "${DMG_PATH}" >/dev/null

rm -rf "${DMG_STAGING}"

echo "▸ Writing SHA-256 checksums..."
(cd "${DIST_DIR}" && shasum -a 256 "${APP_NAME}-${VERSION}-macos.dmg" "${APP_NAME}-${VERSION}-macos.zip" > checksums.txt)

echo "✓ Done!"
ls -lh "${DIST_DIR}"
cat "${DIST_DIR}/checksums.txt"
