#!/bin/zsh
# dist/macwin.app을 만든다. 사용법: Scripts/make-app.sh [버전]
# 애플 개발자 인증서 없이 임시 서명한다. 다른 맥에서 처음 열 때 확인이 필요하다(README).
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-0.1.0}"
APP=dist/macwin.app

# SDK 버전을 직접 적는다. SwiftPM이 최소 버전을 SDK 버전으로 적으면 macOS 26부터 창을 옛 모양으로 그린다(highball#834).
swift build -c release --product Macwin \
  -Xlinker -platform_version -Xlinker macos -Xlinker 15.0 -Xlinker "$(xcrun --show-sdk-version)"

rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Macwin" "$APP/Contents/MacOS/Macwin"
cp spike/engine-manifest.json Resources/steam.json Resources/AppIcon.icns LICENSE "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>Macwin</string>
  <key>CFBundleIdentifier</key><string>xyz.yoonrobin.macwin</string>
  <key>CFBundleName</key><string>macwin</string>
  <key>CFBundleDisplayName</key><string>macwin</string>
  <key>CFBundleDevelopmentRegion</key><string>ko</string>
  <key>CFBundleLocalizations</key><array><string>ko</string></array>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.games</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>GPL-3.0. Highball © gauthierpiarrette, macwin © Yoon-robin</string>
  <key>NSLocalNetworkUsageDescription</key><string>스팀이 같은 네트워크에 있는 기기를 찾을 때 써요.</string>
  <key>NSMicrophoneUsageDescription</key><string>CS2에서 음성 채팅을 할 때 써요.</string>
</dict></plist>
PLIST

codesign --force -s - "$APP"
codesign --verify --strict "$APP"
echo "만들었어요: $APP ($VERSION)"
