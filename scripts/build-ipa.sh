#!/usr/bin/env bash
# AltStore용 IPA를 만든다. (임시 ad-hoc 서명만 하고, 실제 서명은 AltStore가 한다) (macOS + Xcode 필요, GitHub Actions에서 사용)
# 사용법: scripts/build-ipa.sh [출력 경로, 기본값 build/Someday.ipa]
#
# 서명은 AltStore/SideStore가 설치할 때 무료 Apple ID로 한다.
set -euo pipefail

OUT="${1:-build/Someday.ipa}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DERIVED="$ROOT/build/DerivedData"
WORK="$ROOT/build/ipa"

cd "$ROOT"
rm -rf "$WORK"
mkdir -p "$WORK/Payload" "$(dirname "$OUT")"

set -o pipefail
xcodebuild \
  -project Someday.xcodeproj \
  -scheme Someday \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build | tee "$ROOT/build/ipa-build.log" | grep -E "error:|BUILD (SUCCEEDED|FAILED)" || true
grep -q "BUILD SUCCEEDED" "$ROOT/build/ipa-build.log"

APP="$DERIVED/Build/Products/Release-iphoneos/Someday.app"
test -d "$APP" || { echo "Someday.app을 찾지 못함: $APP" >&2; exit 1; }

cp -R "$APP" "$WORK/Payload/"

# 임시(ad-hoc) 서명 + 최소 entitlements.
# 서명이 아예 없으면 AltStore가 entitlements를 읽지 못해
# "The data couldn't be read because it isn't in the correct format." 오류가 난다.
# 실제 서명은 설치할 때 AltStore가 무료 Apple ID로 다시 한다.
ENT="$WORK/entitlements.plist"
cat > "$ENT" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>get-task-allow</key>
	<true/>
</dict>
</plist>
PLIST
codesign --force --sign - --entitlements "$ENT" --timestamp=none "$WORK/Payload/Someday.app"
codesign --display --entitlements - "$WORK/Payload/Someday.app"
codesign --verify --verbose "$WORK/Payload/Someday.app"

(cd "$WORK" && zip -qry "$ROOT/build/Someday.ipa.tmp" Payload)
mv "$ROOT/build/Someday.ipa.tmp" "$OUT"

echo "IPA 완성: $OUT ($(du -h "$OUT" | cut -f1))"
