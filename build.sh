#!/bin/zsh
# Uygulamayı derler ve build/MacHost.app olarak paketler.
# "./build.sh install" ayrıca /Applications klasörüne kurup başlatır.
set -euo pipefail
cd "${0:A:h}"

swift build -c release
bin="$(swift build -c release --show-bin-path)"
app="$PWD/build/MacHost.app"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/MacHost" "$app/Contents/MacOS/MacHost"
cp Resources/Info.plist "$app/Contents/Info.plist"
# actool arka planda açık kalıp göreli yolları eski klasöre göre çözebilir; yollar tam olmalı.
xcrun actool "$PWD/Resources/AppIcon.icon" --compile "$app/Contents/Resources" \
    --app-icon AppIcon --platform macosx --minimum-deployment-target 14.0 \
    --output-partial-info-plist "$PWD/build/icon.plist" >/dev/null
codesign --force --options runtime --sign - "$app"
echo "Hazır: $app"

if [[ "${1:-}" == "install" ]]; then
    target="/Applications/MacHost.app"
    pkill -x MacHost && sleep 1 || true
    rm -rf "$target"
    cp -R "$app" "$target"
    open "$target"
    echo "Kuruldu: $target"
fi
