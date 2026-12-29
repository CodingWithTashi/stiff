# Stiff

A macOS menu bar app that shows your open windows in turn, each for its share of the time. In VS Code, Xcode and Android Studio it also moves to the next open file on every turn.

It can also play a script in those editors: a short list of steps that scroll, change tabs and open files, and that can't change a file. See [Play a script](#play-a-script).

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

## Play a script

A script plays a fixed list of steps once in your open editor windows, so you can watch and record how an editor responds to them. Playback is made to be seen, not to pass for someone working:

- A banner at the top of the screen says a script is playing. It shows in screenshots and recordings.
- The script sets the timing. The same script plays the same way every time.
- It plays once and stops. Move the mouse, click or press a key and it stops at once.

To play one:

1. Open the files you want in VS Code, Xcode or Android Studio.
2. Click the globe. Give the editor windows to play in a percentage above 0.
3. Pick a **Script** and click **Play in editors**. Let go of the mouse during the 3-second countdown.

When it ends, the panel says how it went. As with file switching, the editor's menus need to be in English.

### Write a script

**Show scripts** opens `~/Library/Application Support/Stiff/Scripts`. Stiff puts a `sample.json` there the first time. Every `.json` file in that folder is a script:

```json
{
  "gap": 1,
  "steps": [
    {"do": "scroll", "ticks": 20},
    {"do": "pause", "seconds": 2},
    {"do": "nextTab"},
    {"do": "openFile", "name": "README.md"}
  ]
}
```

`gap` is the wait between steps in seconds, from 0 to 60. It is 1 if you leave it out. A script has 1 to 200 steps.

| Step | What it does |
| --- | --- |
| `{"do": "scroll", "ticks": 20}` | Turns the scroll wheel 20 notches down over the editor. A negative number scrolls up. From -500 to 500. |
| `{"do": "scroll", "ticks": 20, "perSecond": 30}` | The same at 30 notches a second instead of 10. From 1 to 60. |
| `{"do": "pause", "seconds": 2}` | Waits. Up to 60 seconds. |
| `{"do": "nextTab"}` | Moves to the next open file. |
| `{"do": "previousTab"}` | Moves to the previous open file. |
| `{"do": "openFile", "name": "README.md"}` | Opens the editor's file search, types the name and opens the first match. |
| `{"do": "openFile", "name": "README.md", "result": 2}` | The same, opening the second match. Up to 20. |
| `{"do": "nextWindow"}` | Moves to the next editor window that has a percentage above 0. |

A step that can't be done, such as `nextWindow` with one editor window or `openFile` with no match, is noted in the trace and the script carries on with the next step.

### What a script can't do

There is no step that types into code, clicks, saves, closes or runs anything.

- Scrolling uses scroll wheel events. Stiff moves the pointer to the middle of the editor window first.
- Tabs and file search use the editor's own menu commands.
- Keys are only sent for `openFile`: the letters of the name, Down, Return, and Escape to close a search with no match. They go to the editor's process only, and only while a one-line text box that appeared after the file search command has the keyboard. If that box doesn't appear, or loses the keyboard, the step ends and no more keys are sent.
- A file name may hold letters, digits and `. _ - /` only, so the editor can't read it as a command.

In VS Code, `openFile` has to ask VS Code to describe its window to accessibility tools, or Stiff can't see the search box. VS Code may show "Screen Reader Optimized" in its status bar while the script plays. Stiff switches this off again when the script ends.

### The trace

Each playback writes a file in `~/Library/Logs/Stiff`, named after its start time. It has one line for everything Stiff did, with `t` as the seconds since the start:

```json
{"action":"start","at":"2026-12-28T20:15:30Z","detail":"sample.json","t":0}
{"action":"step","app":"Code","detail":"scroll down 20","ok":true,"step":1,"t":0.512}
{"action":"scroll","app":"Code","detail":"down","ok":true,"step":1,"t":0.513}
{"action":"result","app":"Code","detail":"done","ok":true,"step":1,"t":2.538}
{"action":"end","detail":"finished","t":31.402}
```

The actions are `step`, `menu`, `scroll`, `key`, `window` and `result`. One that didn't work has `"ok": false`, and a failed step gives the reason in its `result` line. The trace holds app names and what the script says, never window titles or file contents.

## Uninstall

Quit Stiff, then:

```sh
rm -rf /Applications/Stiff.app ~/Library/Logs/Stiff.log ~/Library/Logs/Stiff ~/Library/Application\ Support/Stiff
defaults delete local.stiff
tccutil reset Accessibility local.stiff
```
