#!/bin/zsh
# 단계마다 앱을 실제로 켜서 화면을 찍는다. 맥의 밝기 모드를 바꾸므로 CI에서 쓴다.
# 사용법: Scripts/screenshots.sh <저장할 폴더> <light|dark>
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$1"; LOOK="$2"; mkdir -p "$OUT"
if [ "$LOOK" = dark ]; then defaults write -g AppleInterfaceStyle Dark; else defaults delete -g AppleInterfaceStyle 2>/dev/null || true; fi
for stage in install signIn getGame downloading ready; do
  home="${TMPDIR:-/tmp}/macwin-shot"
  Scripts/fake-home.sh "$home" "$stage"
  open -n --env HIGHBALL_HOME="$home" dist/macwin.app
  sleep 5
  pgrep -x Macwin >/dev/null || { echo "$stage: 앱이 떠 있지 않아요" >&2; exit 1; }
  screencapture -x "$OUT/$LOOK-$stage.png"
  pkill -x Macwin; sleep 1
done
