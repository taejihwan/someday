#!/bin/bash
# iOS 시뮬레이터에서 앱을 화면별로 띄우고 라이트/다크 스크린샷을 찍는다.
# macOS + Xcode 필요. 사용: scripts/screenshots.sh [저장 폴더]
set -euo pipefail

OUT="${1:-screenshots}"
BUNDLE_ID="com.taejihwan.someday"
SCREENS=(calendar day sidebar add edit payments paymentsManage categories holiday todos search settings sounds timetable semester)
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

# 저장 기능 확인: 일정을 하나 추가하고 앱을 완전히 끈 뒤 다시 켜서 남아 있는지 본다
xcrun simctl launch "$UDID" "$BUNDLE_ID" -persist YES -smokeAdd YES >/dev/null
sleep 4
xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
sleep 1
STORE="$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data)/Library/Application Support/default.store"
if sqlite3 "$STORE" "SELECT ZTITLE FROM ZEVENTRECORD;" 2>/dev/null | grep -q "저장 확인용 일정"; then
  echo "✅ 저장 확인: 앱을 껐다 켜도 일정이 디스크(SwiftData)에 남아 있음" | tee "$OUT/persistence.txt"
else
  echo "❌ 저장 확인 실패: 저장소에서 일정을 찾지 못함 ($STORE)" | tee "$OUT/persistence.txt"
  ls -la "$(dirname "$STORE")" || true
fi
for appearance in light dark; do
  xcrun simctl ui "$UDID" appearance "$appearance"
  xcrun simctl launch "$UDID" "$BUNDLE_ID" -screen calendar -persist YES >/dev/null
  sleep 3
  xcrun simctl io "$UDID" screenshot "$OUT/${appearance}-persistence.png" >/dev/null
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
done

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
