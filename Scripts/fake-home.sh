#!/bin/zsh
# 앱이 특정 단계로 보이게 하는 가짜 저장 폴더를 만든다. 자동 시험과 화면 캡처가 같이 쓴다.
# 사용법: Scripts/fake-home.sh <폴더> <install|signIn|getGame|downloading|ready>
set -euo pipefail
HOME_DIR="$1"; STAGE="$2"
MANIFEST="$(cd "$(dirname "$0")/.." && pwd)/spike/engine-manifest.json"

rm -rf "$HOME_DIR"; mkdir -p "$HOME_DIR"
[ "$STAGE" = install ] && exit 0

ID=$(plutil -extract id raw -o - "$MANIFEST")
ENGINE="$HOME_DIR/engines/$ID"; WINE="$ENGINE/engine/lib/wine"
mkdir -p "$ENGINE/engine/bin" "$WINE"/{x86_64-windows,i386-windows,x86_64-unix}
cp "$MANIFEST" "$ENGINE/manifest.json"
touch "$ENGINE"/engine/bin/{wine,wineserver} "$WINE"/x86_64-windows/{kernel32,ntdll}.dll "$WINE/i386-windows/kernel32.dll" "$WINE/x86_64-unix/ntdll.so"

BOTTLE="$HOME_DIR/bottles/CS2"; STEAM="$BOTTLE/drive_c/Program Files (x86)/Steam"
mkdir -p "$STEAM"/{config,steamapps,logs}
echo "{\"formatVersion\": 3, \"name\": \"CS2\", \"engineID\": \"$ID\"}" > "$BOTTLE/bottle.json"
# 가장 작은 PE 머리글: "MZ", 0x3c에 0x40, 0x40에 "PE\0\0".
{ printf 'MZ'; head -c 58 /dev/zero; printf '\x40\0\0\0PE\0\0'; head -c 64 /dev/zero; } > "$STEAM/steam.exe"
[ "$STAGE" = signIn ] && exit 0

printf '"users"\n{\n\t"76561197960265729"\n\t{\n\t\t"PersonaName"\t\t"tester"\n\t\t"Timestamp"\t\t"1766500000"\n\t}\n}\n' > "$STEAM/config/loginusers.vdf"
[ "$STAGE" = getGame ] && exit 0

case "$STAGE" in
  downloading) FLAGS=1026; DONE=30000000000 ;;
  ready) FLAGS=4; DONE=60000000000 ;;
  *) echo "모르는 단계: $STAGE" >&2; exit 2 ;;
esac
cat > "$STEAM/steamapps/appmanifest_730.acf" <<ACF
"AppState"
{
	"appid"		"730"
	"name"		"Counter-Strike 2"
	"StateFlags"		"$FLAGS"
	"installdir"		"Counter-Strike Global Offensive"
	"BytesToDownload"		"60000000000"
	"BytesDownloaded"		"$DONE"
}
ACF
