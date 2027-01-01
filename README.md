<img src="docs/icon.png" width="96" alt="NotchTodo icon">

# NotchTodo

A native macOS to-do app that lives in the MacBook notch, inspired by the iPhone's Dynamic Island.

![Animated demo: opening the notch, adding a task, switching themes and the pill on an external display](docs/demo.gif)

*Animated demo.* [Download the video with sound](https://github.com/Eng-Kandil/NotchTodo/raw/main/docs/demo.mp4) (34 seconds, 5.6 MB)

![The open panel in the Classic, Aurora, Paper and Terminal themes](docs/themes.png)

*Rendered from the app's interface with sample tasks; the camera notch is drawn in.*

## What it does

- **Shows what's left.** The number of remaining tasks sits beside the notch.
- **Opens on hover.** Add, check off and delete tasks in a panel that grows out of the notch.
- **Doesn't interrupt you.** You can type a task while the app you were using stays active.
- **Works on other screens.** Displays without a notch get a floating pill, which tucks away when an app fills the screen.
- **Has five themes:** Classic, Liquid Glass, Aurora, Paper and Terminal.
- **Stays private.** Tasks are saved on your Mac. There's no account, and the sandboxed app has no network permission.

There's no Dock icon. Quit, themes and "Open at login" are at the bottom of the panel.

## Download

**[Download NotchTodo](https://github.com/Eng-Kandil/NotchTodo/releases/latest/download/NotchTodo.zip)** for macOS 14 or later (Apple silicon and Intel).

1. Unzip it and drag **NotchTodo** into your Applications folder.
2. Open it. macOS blocks it the first time, because the app isn't notarized by Apple.
3. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. You only do this once.

If you'd rather not run an app that Apple hasn't checked, you can read the code and build it yourself.

## Build it yourself

You need Xcode 26 or later. Liquid Glass needs macOS 26; older versions use a similar blur. So far it has only been tested on macOS 27.3.

```bash
git clone https://github.com/Eng-Kandil/NotchTodo.git
cd NotchTodo
./run.sh install
```

This builds the app, puts it in your Applications folder and opens it.

To work on the code, open `NotchTodo.xcodeproj` in Xcode and press Run, or use `./run.sh`. That starts **NotchTodo Dev**, a separate app with its own tasks. Only one of the two runs at a time.

## How it works

Built with Swift, SwiftUI and AppKit, with no third-party code.

| File | Role |
|---|---|
| `NotchPanel.swift` | The floating window. It can take the keyboard without activating the app. |
| `ScreenGeometry.swift` | Measures the notch on each display. |
| `IslandManager.swift` | Keeps one island per display; handles Spaces and full screen. |
| `IslandController.swift` | Decides when to open, close and take the keyboard. |
| `IslandView.swift`, `TaskPanel.swift` | The interface. |
| `Theme.swift` | The themes and the picker. |
| `TaskStore.swift` | The task list, saved as a JSON file. |
| `SingleCopy.swift` | Stops two running copies from overwriting each other's tasks. |

Three decisions worth knowing:

1. **The window never resizes during the animation.** It's a fixed transparent canvas and only the shape inside it animates, which keeps it smooth. Clicks outside the shape pass through.
2. **The keyboard is only taken when you click the text field.** Hovering or checking off a task never steals your typing.
3. **The newest copy wins.** A new copy asks older ones to quit and waits for them before loading the tasks.

## Tests

Debug builds include a self-test that drives the real windows with simulated input. It uses its own files, never your tasks. Don't click or switch apps while it runs (about 30 seconds).

```bash
./run.sh
"build.noindex/Build/Products/Debug/NotchTodo Dev.app/Contents/MacOS/NotchTodo Dev" --selftest
```

## About

I'm a web developer and this was my first Swift project. I set the requirements, tested each version and directed the changes; the code was written with [Claude Code](https://claude.com/claude-code).
