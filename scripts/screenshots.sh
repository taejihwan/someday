#!/bin/bash
# iOS 시뮬레이터에서 앱을 화면별로 띄우고 라이트/다크 스크린샷을 찍는다.
# macOS + Xcode 필요. 사용: scripts/screenshots.sh [저장 폴더]
set -euo pipefail

OUT="${1:-screenshots}"
BUNDLE_ID="com.taejihwan.someday"
SCREENS=(calendar sidebar add edit payments paymentsManage categories holiday)
DEVICE_NAME="Someday Screenshots"

mkdir -p "$OUT"

# 매번 같은 화면 크기가 나오도록 iPhone 16 시뮬레이터를 새로 만든다
UDID=$(xcrun simctl create "$DEVICE_NAME" com.apple.CoreSimulator.SimDeviceType.iPhone-16)
trap 'xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true; xcrun simctl delete "$UDID" >/dev/null 2>&1 || true' EXIT
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b

xcodebuild \
  -project Someday.xcodeproj \
  -scheme Someday \
  -configuration Debug \
  -destination "id=$UDID" \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build -quiet

APP="build/DerivedData/Build/Products/Debug-iphonesimulator/Someday.app"
xcrun simctl install "$UDID" "$APP"

# 상태 표시줄 고정 (시간 9:41, 배터리 가득)
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3 --dataNetwork wifi

for appearance in light dark; do
  xcrun simctl ui "$UDID" appearance "$appearance"
  for screen in "${SCREENS[@]}"; do
    xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl launch "$UDID" "$BUNDLE_ID" -screen "$screen" >/dev/null
    sleep 3   # 시트/사이드바 애니메이션이 끝날 때까지
    xcrun simctl io "$UDID" screenshot "$OUT/${appearance}-${screen}.png" >/dev/null
    echo "📸 $OUT/${appearance}-${screen}.png"
  done
done
