#!/bin/bash
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd -P)"
output="$(mktemp -d /tmp/maccare-package.XXXXXX)"
printf 'Preserved output directory: %s\n' "$output"
export CLANG_MODULE_CACHE_PATH="$output/clang"

cd "$repo"
options=(--scratch-path "$output/build" --cache-path "$output/cache"
         --config-path "$output/config" --security-path "$output/security"
         --disable-sandbox --configuration release)
for arch in arm64 x86_64; do
    swift build "${options[@]}" --arch "$arch" --product MacCare
done

# SwiftPM scratch products for each explicit architecture are in separate directories.
stage="$output/stage"
app="$stage/MacCare.app"
mkdir -p "$app/Contents/MacOS"
binary="$app/Contents/MacOS/MacCare"
lipo -create "$output/build/arm64-apple-macosx/release/MacCare" \
    "$output/build/x86_64-apple-macosx/release/MacCare" -output "$binary"
lipo "$binary" -verify_arch arm64 x86_64
lipo -archs "$binary"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>MacCare</string>
  <key>CFBundleIdentifier</key><string>io.github.dat2309.MacCare</string>
  <key>CFBundleName</key><string>MacCare</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>2.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
</dict>
</plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none --options runtime "$app"
codesign --verify --strict "$app"
hdiutil makehybrid -hfs -hfs-volume-name MacCare -o "$output/MacCare-master.dmg" "$stage"
hdiutil convert -format UDZO -o "$output/MacCare.dmg" "$output/MacCare-master.dmg"
hdiutil verify "$output/MacCare.dmg"
shasum -a 256 "$output/MacCare.dmg" | tee "$output/SHA256.txt"
