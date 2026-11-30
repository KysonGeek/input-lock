#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="build/输入法锁.app"
mkdir -p "$app/Contents/MacOS"
xcrun clang -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-parameter -O2 \
    Sources/main.m -framework Cocoa -framework Carbon -o "$app/Contents/MacOS/InputLock"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
