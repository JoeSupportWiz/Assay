# Testing

What has been tried, what each result proves, and how to repeat it.

## What’s been tested

| What | So far |
| --- | --- |
| The rules behind the tools | 27 checks on made-up files, on every pull request and every push to `main` |
| The interface | Photographed in the iOS Simulator in light and dark, in all five themes, with the largest text, on the smallest and the largest iPhone, and on iOS 17, 18 and 26 |
| A signed build on a real iPhone | Not yet |
| Apple’s developer API, AI providers, a USB backup, Bluetooth and a real network | Not yet. The checks use throwaway keys, sample devices and made-up answers |

## What a result proves

| Evidence | It shows | It doesn’t show |
| --- | --- | --- |
| A simulator picture | The page draws as pictured | How hardware, permissions or an install behave |
| A check | The same code the app runs handled those inputs | That a particular iPhone, account or file will behave |
| A Demo receipt | A simulated change was written and read back | A repair to a real iPhone |
| An unsigned build | The app compiles for iPhone | That it installs or launches once signed |

## Run the checks

On a Mac with Xcode:

```sh
scripts/check.sh                    # all of them, in a minute or two
scripts/check.sh scenes file-vault  # only these
scripts/check.sh --list             # their names
```

They need no simulator, network or iPhone, and touch nothing outside a temporary folder. Most are named after their folder in `tests`. `mac-helper`, `mac-helper-package`, `minis`, `brand` and `links` look at other parts of the repository.

## Photograph the app

1. On GitHub, open **Actions → Assay iOS CI → Run workflow** and leave the mode on `screenshots`.
2. Choose what to photograph: `pages`, `states` and `themes`, or `all` for the three together. `sizes` is the smallest and the largest iPhone. `iphone` is the app without samples, as your own iPhone shows it. `asks` is what Assay asks before it throws something away. `moves` films it changing tabs, opening pages and running a fix, and `openings` times how long each tab and page takes to open. The app for those two is built with optimisation, because an ordinary debug build is slower than the one people get.
3. Choose an iOS version. `17` is downloaded first, so allow ten more minutes.
4. When the run has finished, download **Assay-screens** from its page.

Each picture is taken once the screen has stopped changing. A simulator that has just started can take half a minute to show its first page, so an empty one gets well over a minute. If it still comes out empty, or shows the Home Screen because Assay quit, the run fails, and the log says what the app and iOS were doing. `starts` opens every tab on eight iPhones that have only just started, to catch exactly that. `returns` leaves Assay with the privacy lock on and comes back, five times, then chooses a file and changes the look halfway. It fails if anything shows through the lock, if the lock covers what it shouldn’t, or if an open page has lost its work.

The latest set is in [`docs/app-screens`](app-screens/README.md). To redraw the pictures in the README from it, run `python3 scripts/readme_art.py`.

With an app you built yourself, the same script runs on your Mac:

```sh
ASSAY_CAPTURE_SET=pages scripts/screenshots.sh path/to/Assay.app some/folder
```

## Make an unsigned build

Run the same workflow with the mode set to `ipa` and download **Assay-unsigned-ipa**. Sign it with your own certificate before you install it. If it was made from `main`, you can also fetch it from [inside Assay](features/assay-builds.md).

## On your own iPhone

Settings, Bluetooth, your network, Files, widgets and the privacy lock can only be tried on a device. If you do, note the iOS version, the engine, what you expected and what happened. Never post device identifiers, keys, profiles or whole logs.
