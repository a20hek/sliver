#!/bin/sh
# ./build.sh            builds .build/Sliver.app
# ./build.sh install    builds, copies it to /Applications and opens it
# ./build.sh test       runs the tests
set -e
cd "$(dirname "$0")"
mkdir -p .build
if [ "$1" = test ]; then
	swiftc Sources/Meter.swift Sources/Span.swift Sources/Goal.swift Tests/main.swift -o .build/tests
	exec .build/tests
fi

app=.build/Sliver.app
mkdir -p $app/Contents/MacOS $app/Contents/Resources
swiftc -Osize -wmo -target "$(uname -m)-apple-macos14.0" Sources/*.swift -o $app/Contents/MacOS/Sliver
strip -x $app/Contents/MacOS/Sliver
cp Info.plist $app/Contents/Info.plist
cp Sliver.icns $app/Contents/Resources/Sliver.icns
codesign --force --sign - $app

if [ "$1" = install ]; then
	pkill -x Sliver && sleep 0.5 || true
	rm -rf /Applications/Sliver.app
	cp -R $app /Applications/
	open /Applications/Sliver.app
fi
