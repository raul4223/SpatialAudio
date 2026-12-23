#!/bin/bash
# Produce a signed Sparkle feed and a drag-to-install DMG. Never publishes.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -m) == arm64 ]] || { echo 'Build the arm64 release on Apple Silicon.' >&2; exit 1; }
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
account=$(plutil -extract CFBundleIdentifier raw Info.plist)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
# The same certificate in every release keeps the audio permission after updates.
export CODE_SIGN_IDENTITY="SpatialAudio Self Signed"
security find-identity -p codesigning | grep -Fq "\"$CODE_SIGN_IDENTITY\"" || {
    echo 'Certificado ausente. Rode Scripts/identity.sh ou restaure a cópia da chave.' >&2
    exit 1
}
./test.sh
./build.sh --updates
source Scripts/sparkle.sh
app=.build/SpatialAudio.app
publicKey=$(plutil -extract SUPublicEDKey raw "$app/Contents/Info.plist")
[[ "$("$sparkle/bin/generate_keys" --account "$account" -p)" == "$publicKey" ]] || {
    echo 'A chave local não corresponde à chave pública do app.' >&2
    exit 1
}
out=$(mktemp -d "$PWD/.build/release-$version.XXXXXX")
name="SpatialAudio-$version-arm64.zip"
ditto -c -k --keepParent --norsrc --noextattr --noacl "$app" "$out/$name"
repo=https://github.com/raul4223/SpatialAudio
"$sparkle/bin/generate_appcast" --account "$account" --maximum-deltas 0 \
    --download-url-prefix "$repo/releases/download/v$version/" \
    --link "$repo/releases/tag/v$version" "$out"
grep -Fq "sparkle:edSignature=" "$out/appcast.xml"
grep -Fq "$repo/releases/download/v$version/$name" "$out/appcast.xml"
# Keep the DMG out of generate_appcast so Sparkle always selects the ZIP.
Scripts/dmg.sh "$out/$name"
(cd "$out" && shasum -a 256 "$name" "${name%.zip}.dmg" > SHA256SUMS)
echo "$out"
