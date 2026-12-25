APP := .build/Sliver.app
SOURCES := $(shell find Sources -name '*.swift')

# Small before fast: there's hardly any work to speed up, and less code is less to load.
SWIFTFLAGS := -swift-version 6 -default-isolation MainActor -target $(shell uname -m)-apple-macos27.0 \
	-Osize -wmo -enforce-exclusivity=unchecked \
	-Xfrontend -disable-reflection-metadata -Xfrontend -disable-dynamic-actor-isolation \
	-Xlinker -dead_strip -Xlinker -no_exported_symbols -Xlinker -no_function_starts -Xlinker -objc_stubs_small

.PHONY: app install test icon

app: $(APP)

$(APP): $(SOURCES) Resources/Info.plist Resources/AppIcon.icns Makefile
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	swiftc $(SWIFTFLAGS) $(SOURCES) -o $(APP)/Contents/MacOS/Sliver
	strip -x $(APP)/Contents/MacOS/Sliver
	cp Resources/Info.plist $(APP)/Contents/
	cp Resources/AppIcon.icns $(APP)/Contents/Resources/
	codesign --force --sign - $(APP)

install: app
	pkill -x Sliver && sleep 0.5 || true
	rm -rf /Applications/Sliver.app
	cp -R $(APP) /Applications/
	open /Applications/Sliver.app

# The Command Line Tools have Swift Testing's macros, but SwiftPM doesn't always look where they are.
test:
	swift test -Xswiftc -plugin-path -Xswiftc $(dir $(shell xcrun --find swift))../lib/swift/host/plugins/testing

icon:
	swift Scripts/make-icon.swift
