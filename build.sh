#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=27.0
export CLANG_MODULE_CACHE_PATH="$PWD/.build/modules"
bundle="$PWD/.build/SpatialAudio.app"
if [[ -e "$bundle" ]]; then
    # Only the generated bundle is replaced. Never follow the installed app link.
    [[ ! -L "$bundle" && ! -L "$PWD/.build" ]] || exit 1
    rm -rf "$bundle"
fi
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
plist="$bundle/Contents/Info.plist"
cp Info.plist "$plist"
cp Resources/{Front,Overhead,Sides}.webp Resources/Globe.png "$bundle/Contents/Resources/"
Scripts/strings.sh "$bundle/Contents/Resources"
cp LICENSE "$bundle/Contents/Resources/SpatialAudio-LICENSE.txt"
flags=(-swift-version 5 -O)
if [[ "${1:-}" == --updates ]]; then
    source Scripts/sparkle.sh
    mkdir -p "$bundle/Contents/Frameworks"
    ditto "$sparkle/Sparkle.framework" "$bundle/Contents/Frameworks/Sparkle.framework"
    cp "$sparkle/LICENSE" "$bundle/Contents/Resources/Sparkle-LICENSE.txt"
    flags+=(-D UPDATES -F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks)
    plutil -insert SUFeedURL -string "https://github.com/raul4223/SpatialAudio/releases/latest/download/appcast.xml" "$plist"
    plutil -insert SUPublicEDKey -string 'oM5rQOTMRAIWl1xL4HTIPiaE1s4jOg7y/drS1cHI+s8=' "$plist"
    plutil -insert SURequireSignedFeed -bool YES "$plist"
    plutil -insert SUVerifyUpdateBeforeExtraction -bool YES "$plist"
    plutil -insert SUEnableAutomaticChecks -bool YES "$plist"
    plutil -insert SUAllowsAutomaticUpdates -bool NO "$plist"
    plutil -insert SUScheduledCheckInterval -integer 86400 "$plist"
fi
xcrun swiftc -parse-as-library Tests/Icon.swift Sources/Mark.swift -o .build/Icon
.build/Icon
iconutil -c icns .build/SpatialAudio.iconset -o "$bundle/Contents/Resources/SpatialAudio.icns"
xcrun clang++ -std=c++17 -Wall -fobjc-arc -O2 -c Sources/Audio.mm -o .build/Audio.o
xcrun swiftc "${flags[@]}" -import-objc-header Sources/Audio.h Sources/*.swift .build/Audio.o \
  -framework AVFoundation -framework CoreMedia -framework CoreAudio -framework Carbon -lc++ -o "$bundle/Contents/MacOS/SpatialAudio"
codesign --force --sign "${CODE_SIGN_IDENTITY:--}" "$bundle"
codesign --verify --deep --strict "$bundle"
echo "$bundle"
