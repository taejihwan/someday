#!/usr/bin/env bash
# 빌드 번호(CFBundleVersion)를 정한다. GitHub Actions에서 실행 번호를 넘겨 매번 자동으로 1씩 커지게 한다.
# 저장소에 커밋하지 않고 그 실행 안에서만 바꾼다. (설정 → 앱 정보에서 "1.0 (42)"처럼 보임)
# 사용법: scripts/set-build-number.sh <번호>
set -euo pipefail

NUMBER="${1:?빌드 번호를 넘겨 주세요}"
[[ "$NUMBER" =~ ^[0-9]+$ ]] || { echo "숫자만 쓸 수 있어요: $NUMBER" >&2; exit 1; }

PROJECT="$(cd "$(dirname "$0")/.." && pwd)/Someday.xcodeproj/project.pbxproj"
perl -pi -e "s/CURRENT_PROJECT_VERSION = [0-9]+;/CURRENT_PROJECT_VERSION = $NUMBER;/g" "$PROJECT"
echo "빌드 번호: $NUMBER ($(grep -c "CURRENT_PROJECT_VERSION = $NUMBER;" "$PROJECT")곳)"
