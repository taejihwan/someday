#!/bin/bash
# 스크린샷을 저장소의 `screenshots` 브랜치에 올린다 (GitHub Actions에서 실행).
# - 소스 브랜치마다 폴더 하나 (예: main/, claude-foo/) — 다른 브랜치 폴더는 그대로 둔다
# - 브랜치에 기록이 쌓이지 않도록 매번 부모 없는 커밋 하나로 바꿔 올린다
# 사용: scripts/publish-screenshots.sh <스크린샷 폴더> <소스 브랜치> <커밋 SHA>
set -euo pipefail

SRC="$1"
FOLDER="$(echo "$2" | tr '/' '-')"
SHA="$3"
TARGET="screenshots"

export GIT_INDEX_FILE="${RUNNER_TEMP:-/tmp}/screenshots-index"

for attempt in 1 2 3; do
  rm -f "$GIT_INDEX_FILE"
  OLD="$(git ls-remote origin "refs/heads/$TARGET" | cut -f1)"
  if [ -n "$OLD" ]; then
    git fetch --quiet --depth 1 origin "$TARGET"
    git read-tree FETCH_HEAD
    git rm -r -q --cached --ignore-unmatch "$FOLDER"
  else
    git read-tree --empty
  fi

  # 폴더 안 README: GitHub에서 열면 사진이 바로 보이게
  README="$(mktemp)"
  {
    echo "# $2 화면"
    echo
    echo "커밋 \`${SHA:0:7}\` · $(date -u '+%Y-%m-%d %H:%M UTC')"
    echo
    if [ -f "$SRC/persistence.txt" ]; then
      cat "$SRC/persistence.txt"
      echo
    fi
    echo "| 라이트 | 다크 |"
    echo "|---|---|"
    for light in "$SRC"/light-*.png; do
      name="$(basename "$light" .png)"; name="${name#light-}"
      echo "| **$name**<br><img src=\"light-$name.png\" width=\"280\"> | <br><img src=\"dark-$name.png\" width=\"280\"> |"
    done
  } > "$README"
  git update-index --add --cacheinfo "100644,$(git hash-object -w "$README"),$FOLDER/README.md"

  for png in "$SRC"/*.png; do
    git update-index --add --cacheinfo "100644,$(git hash-object -w "$png"),$FOLDER/$(basename "$png")"
  done

  TREE="$(git write-tree)"
  COMMIT="$(git commit-tree "$TREE" -m "$2 화면 스크린샷 (${SHA:0:7})")"

  if git push --quiet --force-with-lease="refs/heads/$TARGET:$OLD" origin "$COMMIT:refs/heads/$TARGET"; then
    echo "올림: https://github.com/${GITHUB_REPOSITORY:-}/tree/$TARGET/$FOLDER"
    exit 0
  fi
  echo "다른 브랜치가 먼저 올려서 다시 시도 ($attempt)"
  sleep $((attempt * 3))
done
exit 1
