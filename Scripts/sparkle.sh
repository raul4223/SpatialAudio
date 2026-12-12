#!/bin/bash
# Sourced by build.sh and release.sh from the repository root.
sparkle="$PWD/.build/sparkle-2.10.1"
archive="$sparkle/Sparkle.tar.xz"
digest=1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27
mkdir -p "$sparkle"
if [[ ! -f "$archive" ]]; then
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 \
        https://github.com/sparkle-project/Sparkle/releases/download/2.10.1/Sparkle-2.10.1.tar.xz \
        -o "$archive.part"
    mv "$archive.part" "$archive"
fi
printf '%s  %s\n' "$digest" "$archive" | shasum -a 256 -c -
tar -xf "$archive" -C "$sparkle" Sparkle.framework bin LICENSE
codesign --verify --deep --strict "$sparkle/Sparkle.framework"
