#!/bin/bash
# Build the Finder installer from the exact archive already signed for Sparkle.
set -euo pipefail
cd "$(dirname "$0")/.."
zip=${1:?Expected a release ZIP}
out="${zip%.zip}.dmg"
volume=/Volumes/SpatialAudio
[[ -f "$zip" && "$zip" == *.zip && ! -e "$out" ]] || exit 1
[[ ! -e "$volume" ]] || { echo "Eject $volume first." >&2; exit 1; }
work=$(mktemp -d "$PWD/.build/installer.XXXXXX")
image="$work/installer.dmg"
mounted=false
cleanup() {
    if [[ "$mounted" == true ]]; then hdiutil detach -quiet "$volume" || return 1; fi
    rm -f "$image" "$work/background.tiff"
    rmdir "$work"
}
trap cleanup EXIT
xcrun swift Scripts/InstallerBackground.swift "$work/background.tiff"
hdiutil create -quiet -size 80m -fs HFS+ -volname SpatialAudio "$image"
hdiutil attach -quiet -noautoopen -nobrowse -mountpoint "$volume" "$image"
mounted=true
mkdir "$volume/.background"
cp "$work/background.tiff" "$volume/.background/"
ditto -x -k "$zip" "$volume"
codesign --verify --deep --strict "$volume/SpatialAudio.app"
ln -s /Applications "$volume/Applications"
cp "$volume/SpatialAudio.app/Contents/Resources/SpatialAudio.icns" "$volume/.VolumeIcon.icns"
SetFile -a C "$volume"

osascript <<'APPLESCRIPT'
tell application "Finder"
    tell disk "SpatialAudio"
        open
        delay 1
        set win to container window
        set current view of win to icon view
        set toolbar visible of win to false
        set statusbar visible of win to false
        set opts to icon view options of win
        set arrangement of opts to not arranged
        set icon size of opts to 118
        set text size of opts to 13
        set background picture of opts to file ".background:background.tiff"
        set position of item "SpatialAudio.app" to {174, 209}
        set position of item "Applications" to {486, 209}
        delay 0.5
        set bounds of win to {160, 100, 820, 522}
        delay 0.5
        if (get bounds of win) is not {160, 100, 820, 522} then error "Unexpected Finder window size"
        update without registering applications
        delay 2
        close
    end tell
end tell
APPLESCRIPT
test -s "$volume/.DS_Store"
hdiutil detach -quiet "$volume"
mounted=false
hdiutil convert -quiet "$image" -format UDZO -o "$out"
hdiutil verify -quiet "$out"
