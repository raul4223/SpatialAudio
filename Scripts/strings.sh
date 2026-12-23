#!/bin/bash
# Write the two languages into the bundle. Fails if a text has no translation.
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:?Expected the Resources folder of the app}
plutil -lint -s Resources/en.strings
missing=0
while IFS= read -r key; do
    grep -Fq "\"$key\" = " Resources/en.strings || { echo "Sem tradução: $key" >&2; missing=1; }
done < <(grep -ohE '(\btr\(|NSLocalizedString\(@)"[^"]+"' Sources/*.swift Sources/*.mm | sed -E 's/^[^"]*"//; s/"$//' | sort -u)
[[ $missing == 0 ]] || exit 1
mkdir -p "$out/en.lproj" "$out/pt-BR.lproj"
cp Resources/en.strings "$out/en.lproj/Localizable.strings"
sed -E 's/^("[^"]+") = .*/\1 = \1;/' Resources/en.strings > "$out/pt-BR.lproj/Localizable.strings"
printf '"NSAudioCaptureUsageDescription" = "%s";\n' \
    "SpatialAudio uses the audio from your apps to create spatial sound in your headphones in real time. Nothing is recorded or sent." \
    > "$out/en.lproj/InfoPlist.strings"
printf '"NSAudioCaptureUsageDescription" = "%s";\n' "$(plutil -extract NSAudioCaptureUsageDescription raw Info.plist)" \
    > "$out/pt-BR.lproj/InfoPlist.strings"
