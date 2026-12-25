# Sliver

How much of the day, week, month or year is gone, in the Mac menu bar.

- `./build.sh` builds `Sliver.app`; `./build.sh test` runs the tests.
- Click a row to show it in the menu bar. The blue bar is the one showing.
- `Sources/Span.swift` works out the numbers and the next moment they change. The app sleeps until then.
- Plain AppKit on purpose: SwiftUI and SF Symbols are what make small menu bar apps big.
