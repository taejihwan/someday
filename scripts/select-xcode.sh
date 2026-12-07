#!/usr/bin/env bash
# GitHub Actions 러너에서 가장 새 Xcode 26을 고른다 (AlarmKit = iOS 26 SDK가 필요).
# 없으면 기본 Xcode를 그대로 쓴다 → 앱은 빌드되지만 알람은 알림 소리로만 울린다.
# 사용법: scripts/select-xcode.sh [--simulator]
#   --simulator: 시뮬레이터(테스트·스크린샷)가 필요할 때. 그 Xcode의 iOS 시뮬레이터가 없으면 기본 Xcode로 되돌린다.
set -uo pipefail

NEED_SIM="${1:-}"
DEFAULT="$(xcode-select -p)"
CANDIDATE="$(ls -d /Applications/Xcode_26*.app 2>/dev/null | sort -V | tail -1)"

if [ -z "$CANDIDATE" ]; then
  echo "Xcode 26이 없어 기본 Xcode를 씁니다: $DEFAULT"
else
  sudo xcode-select -s "$CANDIDATE/Contents/Developer"
  if [ "$NEED_SIM" = "--simulator" ] && ! xcrun simctl list runtimes available 2>/dev/null | grep -q "iOS 26"; then
    echo "$CANDIDATE 에 iOS 26 시뮬레이터가 없어 기본 Xcode로 되돌립니다"
    sudo xcode-select -s "$DEFAULT"
  fi
fi
xcodebuild -version
