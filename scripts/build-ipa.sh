#!/usr/bin/env bash
# 서명하지 않은 IPA를 만든다. (macOS + Xcode 필요, GitHub Actions에서 사용)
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
(cd "$WORK" && zip -qry "$ROOT/build/Someday.ipa.tmp" Payload)
mv "$ROOT/build/Someday.ipa.tmp" "$OUT"

echo "IPA 완성: $OUT ($(du -h "$OUT" | cut -f1))"
