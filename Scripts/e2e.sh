#!/bin/zsh
# 앱의 "설치 시작"을 눌러 엔진, 윈도우 환경, 스팀을 진짜로 설치하고, 스팀이 켜진 뒤 "모두 끄기"까지 본다.
# 로그인과 CS2 실행은 계정이 필요해서 보지 않는다.
# 사용법: Scripts/e2e.sh <저장할 폴더>
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$1"; mkdir -p "$OUT"
export HIGHBALL_HOME="${HIGHBALL_HOME:-$HOME/macwin-e2e}"
STEAM="$HIGHBALL_HOME/bottles/CS2/drive_c/Program Files (x86)/Steam"

# 화면에서 그 식별자의 단추를 찾아 누른다. 단추마다 VoiceOver가 읽을 값도 기록에 남긴다.
press() {
  osascript - "$1" <<'OSA'
on run {wanted}
  set seen to ""
  set target to missing value
  tell application "System Events" to tell process "Macwin"
    set elements to entire contents of window 1
    repeat with element in elements
      try
        if role of element is "AXButton" then
          repeat with one in attributes of element
            try
              set seen to seen & (name of one) & "=" & (value of one as text) & "; "
            on error
              set seen to seen & (name of one) & "=?; "
            end try
          end repeat
          set seen to seen & linefeed
          if value of attribute "AXIdentifier" of element is wanted then set target to element
        end if
      end try
    end repeat
    log seen
    if target is missing value then error "단추가 없어요: " & wanted
    click target
  end tell
  return "눌렀어요: " & wanted
end run
OSA
}
# 스팀이 켜지면 맥이 마이크와 네트워크 권한을 묻는다. 창을 가리므로 모두 거절해 닫는다.
decline_permissions() {
  osascript <<'OSA'
tell application "System Events"
  if not (exists process "UserNotificationCenter") then return "권한 창이 없어요"
  tell process "UserNotificationCenter"
    set declined to 0
    repeat while (exists window 1) and declined < 6
      click (first button of window 1 whose name starts with "Don")
      set declined to declined + 1
      delay 2
    end repeat
  end tell
  return "권한 창을 닫았어요: " & declined
end tell
OSA
}
steam_runs() { pgrep -fi 'steam\.exe' >/dev/null; }
# wait_for <이름> <분> <명령...>: 10초마다 보고 1분마다 화면을 남긴다.
wait_for() {
  local name="$1" limit=$(( $2 * 6 )) i=0; shift 2
  until "$@"; do
    (( i % 6 == 0 )) && { screencapture -x "$OUT/$name-$(( i / 6 ))m.png"; echo "$(date +%T) $name 기다리는 중"; }
    (( ++i > limit )) && { echo "$name: 시간 안에 되지 않았어요" >&2; screencapture -x "$OUT/$name-failed.png"; return 1; }
    pgrep -x Macwin >/dev/null || { echo "$name: 앱이 꺼졌어요" >&2; return 1; }
    sleep 10
  done
  screencapture -x "$OUT/$name-done.png"; echo "$(date +%T) $name 됐어요"
}

open -n --env HIGHBALL_HOME="$HIGHBALL_HOME" dist/macwin.app
sleep 6; screencapture -x "$OUT/start.png"
# 큰 단추는 엔터 키로도 눌려야 한다. 이쪽으로 눌러서 키보드 길도 같이 본다.
osascript -e 'tell application "System Events"' -e 'set frontmost of process "Macwin" to true' -e 'key code 36' -e 'end tell'
wait_for engine 15 test -f "$HIGHBALL_HOME/engines/$(plutil -extract id raw -o - spike/engine-manifest.json)/manifest.json"
wait_for steam-installed 15 test -s "$STEAM/steam.exe"
wait_for steam-unpacked 40 test -d "$STEAM/bin/cef"
wait_for steam-connected 10 test -s "$STEAM/logs/connection_log.txt"
sleep 45; decline_permissions || echo "권한 창을 닫지 못했어요"
# 창이 뜬 뒤 로그인 칸이 나올 때까지 몇 분 더 걸린다. 눈으로 볼 수 있게 30초마다 남긴다.
for i in {1..8}; do sleep 30; screencapture -x "$OUT/steam-window-$i.png"; done
front() { osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'; }
[ "$(front)" != Macwin ] || { echo "로그인 창이 앱 뒤에 숨어 있어요" >&2; exit 1; }
# 사용자가 앱으로 돌아온 뒤에는 "스팀 창 보기"가 스팀을 앞으로 불러야 한다.
osascript -e 'tell application "System Events" to set frontmost of process "Macwin" to true'
sleep 8; [ "$(front)" = Macwin ] || { echo "돌아온 앱에서 자리를 다시 빼앗았어요" >&2; exit 1; }
press showSteam; sleep 15; screencapture -x "$OUT/steam-login.png"
[ "$(front)" != Macwin ] || { echo "스팀 창 보기를 눌러도 앞으로 나오지 않아요" >&2; exit 1; }
grep -a "DesktopLoginWindow.*Sign in" "$STEAM/logs/webhelper.txt" | head -1 || true
grep -a "SetName" "$STEAM/logs/webhelper.txt" || echo "스팀이 만든 화면이 없어요"
steam_runs || { echo "스팀이 돌고 있지 않아요" >&2; exit 1; }
press stopAll
for _ in {1..12}; do steam_runs || break; sleep 5; done
if steam_runs; then echo "모두 끄기 뒤에도 스팀이 돌아요" >&2; exit 1; fi
screencapture -x "$OUT/stopped.png"
echo "설치, 스팀 첫 실행, 모두 끄기까지 됐어요"
