#!/usr/bin/env bash
# 단위 테스트(SomedayTests)를 iOS 시뮬레이터에서 돌린다. (macOS + Xcode 필요)
# 러너마다 설치된 시뮬레이터 이름이 달라서, 테스트용 iPhone 시뮬레이터를 새로 만들어 쓴다.
# 사용법: scripts/run-tests.sh [로그 파일, 기본값 test.log]
set -uo pipefail

LOG="${1:-test.log}"
cd "$(dirname "$0")/.."

# iPhone 16이 있으면 그것, 없으면 설치된 가장 최신 iPhone 기종
TYPE="com.apple.CoreSimulator.SimDeviceType.iPhone-16"
if ! xcrun simctl list devicetypes | grep -q "($TYPE)"; then
  TYPE="$(xcrun simctl list devicetypes | grep -oE 'com\.apple\.CoreSimulator\.SimDeviceType\.iPhone-[0-9A-Za-z-]+' | tail -1)"
fi
UDID="$(xcrun simctl create "Someday Tests" "$TYPE")" || { echo "시뮬레이터를 만들지 못함 ($TYPE)"; exit 1; }
trap 'xcrun simctl delete "$UDID" >/dev/null 2>&1 || true' EXIT
echo "시뮬레이터: $TYPE ($UDID)"

xcodebuild test \
  -project Someday.xcodeproj \
  -scheme Someday \
  -destination "id=$UDID" \
  CODE_SIGNING_ALLOWED=NO \
  > "$LOG" 2>&1
STATUS=$?

# 실패한 테스트와 오류, 요약만 보여 준다
grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)|BUILD FAILED|xcodebuild: error" "$LOG" | tail -n 150
grep -q "TEST SUCCEEDED" "$LOG" && exit 0
exit "${STATUS:-1}"
