# Sliver

How much of the day, week, month or year is gone, in the Mac menu bar. Your own goals too.

- Click a row to show it in the menu bar. The blue bar is the one showing.
- New Goal… adds a number to reach or a date to be ready by. Point at a number goal and press + to count up. Right-click a goal to edit or delete it.

Needs macOS 27. `make install` builds it, copies it to Applications and opens it. `make test` runs the tests.

`Sources/Sliver/Models/TimeSpan.swift` works out the numbers and the next moment they change, and the app sleeps until then. It's plain AppKit on purpose: SwiftUI and SF Symbols are what make small menu bar apps big.
