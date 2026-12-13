#!/usr/bin/env bash
# Builds EnvRedactor.app (universal: Apple Silicon + Intel) — ad-hoc signed, runs offline, no Xcode needed.
# Requires Command Line Tools (already installed if `swift --version` works).
#
# Optional: drop a square `icon.png` (1024×1024 recommended) in this folder
# and it will be baked into the app bundle as AppIcon.icns automatically.
# To generate one from an SF Symbol:  swift make-icon.swift lock.shield

set -euo pipefail

cd "$(dirname "$0")"

APP="EnvRedactor"
BUNDLE="$APP.app"
ID="${BUNDLE_ID:-io.github.envredactor}"
MIN_OS="13.0"
VERSION="1.0.0"

echo "→ Cleaning previous build…"
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS"
mkdir -p "$BUNDLE/Contents/Resources"

SOURCES=(
    EnvRedactorApp.swift LockScreen.swift ContentView.swift
    CommandsView.swift CommandSubstitutor.swift
    LogsView.swift LogFilter.swift HighlightingTextEditor.swift
    DuplicateFinder.swift MergeTemplateSheet.swift EnvMerger.swift
    Project.swift ProjectStore.swift Redactor.swift Vault.swift
    UrlEncoderView.swift TokensView.swift
)

echo "→ Compiling Swift sources (Apple Silicon + Intel)…"
BUILD_TMP="$(mktemp -d)"
for ARCH in arm64 x86_64; do
    swiftc \
        -O \
        -target "${ARCH}-apple-macos${MIN_OS}" \
        -framework SwiftUI \
        -framework AppKit \
        -framework Foundation \
        -framework LocalAuthentication \
        -framework CryptoKit \
        -framework Security \
        -o "$BUILD_TMP/$APP-$ARCH" \
        "${SOURCES[@]}"
done
lipo -create "$BUILD_TMP/$APP-arm64" "$BUILD_TMP/$APP-x86_64" -output "$BUNDLE/Contents/MacOS/$APP"
rm -rf "$BUILD_TMP"

echo "→ Copying translations…"
cp -R Localization/*.lproj "$BUNDLE/Contents/Resources/"

if [ -f icon.png ]; then
    echo "→ Building AppIcon.icns from icon.png…"
    TMP_ICONSET="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "$TMP_ICONSET"

    sips -z 16   16   icon.png --out "$TMP_ICONSET/icon_16x16.png"      >/dev/null
    sips -z 32   32   icon.png --out "$TMP_ICONSET/icon_16x16@2x.png"   >/dev/null
    sips -z 32   32   icon.png --out "$TMP_ICONSET/icon_32x32.png"      >/dev/null
    sips -z 64   64   icon.png --out "$TMP_ICONSET/icon_32x32@2x.png"   >/dev/null
    sips -z 128  128  icon.png --out "$TMP_ICONSET/icon_128x128.png"    >/dev/null
    sips -z 256  256  icon.png --out "$TMP_ICONSET/icon_128x128@2x.png" >/dev/null
    sips -z 256  256  icon.png --out "$TMP_ICONSET/icon_256x256.png"    >/dev/null
    sips -z 512  512  icon.png --out "$TMP_ICONSET/icon_256x256@2x.png" >/dev/null
    sips -z 512  512  icon.png --out "$TMP_ICONSET/icon_512x512.png"    >/dev/null
    sips -z 1024 1024 icon.png --out "$TMP_ICONSET/icon_512x512@2x.png" >/dev/null

    iconutil -c icns "$TMP_ICONSET" -o "$BUNDLE/Contents/Resources/AppIcon.icns"
    rm -rf "$(dirname "$TMP_ICONSET")"
    HAS_ICON=1
else
    echo "→ No icon.png found — building without custom icon."
    HAS_ICON=0
fi

echo "→ Writing Info.plist…"
cat > "$BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$APP</string>
    <key>CFBundleDisplayName</key><string>Env Redactor</string>
    <key>CFBundleIdentifier</key><string>$ID</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key>
    <array><string>en</string><string>pt-BR</string><string>es</string><string>zh-Hans</string></array>
    <key>NSHumanReadableCopyright</key><string>MIT License</string>
    <key>CFBundleExecutable</key><string>$APP</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSMinimumSystemVersion</key><string>$MIN_OS</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
$( [ "$HAS_ICON" = "1" ] && echo "    <key>CFBundleIconFile</key><string>AppIcon</string>" )
</dict>
</plist>
EOF

echo "→ Ad-hoc signing (no Apple ID needed)…"
codesign --force --deep --sign - "$BUNDLE"

if [ "$HAS_ICON" = "1" ]; then
    touch "$BUNDLE"
fi

echo
echo "✅ Build OK"
echo "   $(pwd)/$BUNDLE"
echo
echo "Run with: open '$(pwd)/$BUNDLE'"
echo "Install:  cp -R '$(pwd)/$BUNDLE' /Applications/"
