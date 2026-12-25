#!/bin/zsh
# 단계마다 앱을 실제로 켜서 화면을 찍는다. 맥의 밝기 모드를 바꾸므로 CI에서 쓴다.
# 사용법: Scripts/screenshots.sh <저장할 폴더> <light|dark>
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$1"; LOOK="$2"; mkdir -p "$OUT"
IS_DARK=$([ "$LOOK" = dark ] && echo true || echo false)
now=$(osascript -e 'tell application "System Events" to tell appearance preferences' \
  -e "set dark mode to $IS_DARK" -e 'delay 2' -e 'return dark mode' -e 'end tell')
[ "$now" = "$IS_DARK" ] || { echo "밝기 모드를 $LOOK 로 바꾸지 못했어요" >&2; exit 1; }
for stage in install signIn getGame downloading ready; do
  home="${TMPDIR:-/tmp}/macwin-shot"
  Scripts/fake-home.sh "$home" "$stage"
  open -n --env HIGHBALL_HOME="$home" dist/macwin.app
  sleep 5
  pgrep -x Macwin >/dev/null || { echo "$stage: 앱이 떠 있지 않아요" >&2; exit 1; }
  screencapture -x "$OUT/$LOOK-$stage.png"
  pkill -x Macwin; sleep 1
done
