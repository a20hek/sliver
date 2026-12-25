#!/bin/sh
# Builds Sliver.app next to this file. "./build.sh test" runs the tests instead.
set -e
cd "$(dirname "$0")"
mkdir -p .build
if [ "$1" = test ]; then
	swiftc Sources/Span.swift Tests/main.swift -o .build/tests
	exec .build/tests
fi
swiftc -Osize -wmo -target "$(uname -m)-apple-macos14.0" Sources/*.swift -o .build/Sliver
strip -x .build/Sliver
mkdir -p Sliver.app/Contents/MacOS Sliver.app/Contents/Resources
cp .build/Sliver Sliver.app/Contents/MacOS/Sliver
cp Info.plist Sliver.app/Contents/Info.plist
[ -f Sliver.icns ] && cp Sliver.icns Sliver.app/Contents/Resources/Sliver.icns
codesign --force --sign - Sliver.app
