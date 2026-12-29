# Stiff

A macOS menu bar app that shows your open windows in turn, each for its share of the time. In VS Code, Xcode and Android Studio it also moves to the next open file on every turn.

## Requirements

- macOS 14 or later
- Xcode

## Build

```sh
./build.sh
```

This creates `build/Stiff.app` for the type of Mac you build on (Apple silicon or Intel).

To run the tests:

```sh
swift test
```

## Run

```sh
open build/Stiff.app
```

Stiff has no Dock icon. Look for the globe in the menu bar.

**First time, and after every build:** macOS needs your permission before Stiff can switch windows.

1. Click the globe and turn on **Rotate windows**.
2. In the message, click **Open System Settings** and switch Stiff on.
3. Turn on **Rotate windows** again.

## Install

Quit Stiff from its menu, then:

```sh
ditto build/Stiff.app /Applications/Stiff.app
open /Applications/Stiff.app
```

To update, build again and repeat these steps.

## Use

1. Set the total **Time** and the **Average per window**.
2. Give each window a percentage. Use 0 to leave one out.
3. Turn on **Rotate windows**. It stops when the time is up or when you switch it off.

- Stiff waits while you type and while the screen is locked.
- The Mac stays awake during a run.
- Percentages reset when Stiff quits. Times are saved.
- File switching needs the editor's menus to be in English.

Each run is logged in `~/Library/Logs/Stiff.log`, with app names only.

## Uninstall

Quit Stiff, then:

```sh
rm -rf /Applications/Stiff.app ~/Library/Logs/Stiff.log
defaults delete local.stiff
tccutil reset Accessibility local.stiff
```
