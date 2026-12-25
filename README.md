# ClickApp

Schedule mouse clicks on your Mac, down to the second.

Pick a spot on the screen, set a date and time, and ClickApp clicks it for you. Add as many clicks as you need, each with its own spot and its own time.

<img src="docs/screenshot.png" width="520" alt="The ClickApp window with an app to bring to the front and two clicks to set up">

- **Brings the right app forward.** Choose an app and ClickApp puts it in front before each click, even if it was minimized or covered.
- **Won't click the wrong thing.** If that app's window isn't under the spot, the click is skipped and you're told why.
- **Keeps the Mac awake while it waits.** The countdown shows in the menu bar.
- **Small and private.** The app is under 1 MB, has no dependencies, and never connects to the internet.

## Install

You need macOS 14 or later, and Xcode or the Command Line Tools with Swift 6.

```bash
git clone https://github.com/Gravgor/clickapp.git
cd clickapp
./build.sh
open ClickApp.app
```

The first time, click **Allow…** and turn on ClickApp under **Privacy & Security → Accessibility**. macOS blocks an app from clicking until you do.

You can drag `ClickApp.app` into your Applications folder. If you build it again, macOS sees a new app, so you may have to remove ClickApp from the Accessibility list and allow it again.

## Use

1. Under **Bring to front first**, choose the app you want clicked. Choose **Nothing** to click whatever is on the screen.
2. Set the date and time for each click.
3. Press **Choose Spot**, then click the place you want. This only marks the spot. It doesn't press anything.
4. Press **Start**.

**Show Spots** draws a numbered ring on each spot, so you can check them first. If the click matters, do a trial run a minute ahead.

## Good to know

- **The Mac must be unlocked, with the lid open.** Nothing can click through the lock screen.
- **Spots are fixed places on the screen.** They don't follow a window, so don't move or resize it after choosing.
- **ClickApp has to stay open.** You can close its window, but quitting cancels the clicks.
- **Late clicks are skipped.** If the Mac was asleep and wakes more than 5 seconds after the set time, ClickApp doesn't click.
- **Each click is a single left click, and it happens once.** There are no repeating schedules, double clicks or right clicks.

When a click is skipped, its row says **Missed** and gives the reason.

## Privacy

ClickApp makes no network connections and collects nothing. Your spots, times and chosen app are saved in its preferences on your Mac. It uses the Accessibility permission to click, and doesn't read your screen or your typing.

## Develop

| Folder | What's in it |
| --- | --- |
| `Sources/ClickCore` | Timing and safety rules, with no user interface |
| `Sources/ClickApp` | The window, the spot chooser and the mouse clicks |
| `Tests/ClickCoreTests` | Tests for `ClickCore` |

Run the tests with `swift test`. They need Xcode, and they never move your mouse.

Bug reports and pull requests are welcome.

## License

[MIT](LICENSE)
