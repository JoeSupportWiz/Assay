<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/cover-dark.webp">
    <img src="docs/images/cover-light.webp" alt="Assay. Shows its work. Five screens fanned out like sheets of paper: Signet, Gild, Home, Bluetooth and Cards.">
  </picture>
</p>

# Assay

**A workbench for your iPhone.** Design a look. Inspect an app before you sign it. Find out why the clock is stuck. See the evidence behind every answer.

Native SwiftUI, iOS 17 and later. This is a developer preview, version 0.3.0 (8), and it isn’t on the App Store.

[Screens](docs/app-screens/README.md) · [Guides](docs/README.md) · [Build it](#build-it) · [What it doesn’t do](#what-it-doesnt-do) · [Changelog](CHANGELOG.md)

## It says how it knows

Most apps show you a number. Assay shows you where the number came from.

| Mark | Meaning |
| --- | --- |
| **Observed**, drawn solid | Assay read it |
| **Inferred**, drawn half solid | Worked out from something else, with how sure it is |
| **Unknown**, drawn dashed | iOS doesn’t say, so Assay doesn’t guess |

Anything from the built-in sample device carries a **Demo** stamp.

## Make something

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/make-dark.webp">
    <img src="docs/images/make-light.webp" alt="Scenes with three saved looks, Gild with its settings, Canvas with a wallpaper and Cards with a purple card.">
  </picture>
</p>

- **[Scenes](docs/features/scenes.md)** save a look, a theme with five colours, so you can compare it, switch to it and switch back. Take the colours [from a picture](docs/features/palette-lab.md), export a wallpaper, or [plan a Home Screen page](docs/features/layout-planner.md) around it.
- **[Gild](docs/features/gild.md)** draws what each of 18 iOS settings does, and whether you can go back.
- **[Canvas and Cards](docs/features/canvas-and-cards.md)** swap the pictures in a wallpaper project and design card artwork.

## Look closer

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/inspect-dark.webp">
    <img src="docs/images/inspect-light.webp" alt="The Lab with two findings, Bluetooth devices on a signal ruler, the clock check, and Signet with one problem on a line of expiry dates.">
  </picture>
</p>

- **[Signet](docs/features/signet.md)** opens an app file and shows what each part asks for, what its profiles allow and when they run out.
- **[Clock & Lock Screen](docs/features/clock-check.md)** finds out whether the clock is wrong or only the time on show.
- **[Bluetooth](docs/features/bluetooth.md)** and **[Local network](docs/features/network.md)** show what’s nearby, how strong it is and how fast it answers.
- **[Crash review](docs/features/crash-review.md)** puts a crash report into plain words. **[File Vault](docs/features/file-vault.md)** keeps exact copies of your files. **[Test bench](docs/features/test-bench.md)** compares your iPhone before and after an update.

## Keep the receipt

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/receipts-dark.webp">
    <img src="docs/images/receipts-light.webp" alt="A stuck clock from symptom to review, to a receipt that was read back, to the undo history.">
  </picture>
</p>

[Every change](docs/features/diagnose.md) works the same way. Assay reads the old value, shows you before and after, writes it, reads it back and prints a receipt. Undo puts the old value back, after the same review. In this version only the sample device can be changed, so your iPhone’s settings are safe.

## Wear five looks

<p align="center">
  <img src="docs/images/themes.webp" alt="The Home page in Light, Dark, Millennium, Pinstripe and Wallpaper match.">
</p>

Light, Dark, **Millennium** with its blue title bars from 2001, **Pinstripe** with the gloss of 2007, and **Wallpaper match**, in five colours of your own.

## What it doesn’t do

- **It can’t change system settings on a real iPhone.** On your own phone, Gild and Diagnose explain and preview. They don’t write.
- **It doesn’t sign or install apps.** It inspects them, and can ask Apple for a development profile.
- **It doesn’t back up your iPhone by itself.** It can hand a [USB backup](docs/features/usb-backup.md) to your Mac.
- **It can’t see your wallpaper, your Home Screen or other apps.** iOS doesn’t share them.
- **It hasn’t been tested on a real iPhone.** So far it has run in the Simulator, on iOS 17, 18 and 26. [What’s been tested](docs/TESTING.md).

## Your data

No account, no analytics, no server of its own and no packages from anyone else. This is everyone Assay talks to:

| Who | When |
| --- | --- |
| An AI provider you set up | When you ask a question or test the connection. Before the first question to a hosted provider you read the exact text |
| App Store Connect | When you load your developer team or ask for a profile |
| GitHub | When you fetch a build of Assay |
| Devices near you | When you scan for Bluetooth or look round your network |
| The App Store | When Assay starts, to look for a supporter purchase, and when you open **Support Assay** |

AI keys are kept in the Keychain on your iPhone. Developer keys and GitHub tokens are never saved. [How secrets are handled](SECURITY.md).

## Build it

You need a Mac with Xcode 16.4 or later.

```sh
brew install xcodegen
git clone https://github.com/JoeSupportWiz/Assay.git
cd Assay
xcodegen generate
open Assay.xcodeproj
```

Choose an iPhone simulator and press Run. In the app, tap **Continue**, then **Explore with a demo device**. Most tools come with samples to try.

For your own iPhone, set `CODE_SIGNING_ALLOWED` and `CODE_SIGNING_REQUIRED` to `YES` for both targets in `project.yml`, change both bundle IDs to your own, run `xcodegen generate` again and pick your team in Xcode.

## Find your way round

| Folder | What’s in it |
| --- | --- |
| `App` | The app: `Core`, `Engine`, `DesignSystem` and a folder for each tool in `Features` |
| `Widgets`, `SharedSurfaces` | The widget, the Lock Screen activity and the Control Centre button |
| `Mac/usb-backup` | The [helper](Mac/usb-backup/README.md) that runs a USB backup on your Mac |
| `integrations/minis` | A read-only server that lets Minis compare [reports you export](docs/features/minis.md) |
| `brand` | [The mark, the icons and their sources](brand/README.md) |
| `tests`, `scripts` | [The checks](docs/TESTING.md) and what draws these pictures |
| `docs` | [Guides](docs/README.md), [screens](docs/app-screens/README.md), [how the interface is built](docs/DESIGN_SYSTEM.md) and [where it all started](docs/archive/README.md) |

Found a bug, or have an idea? [Open an issue](https://github.com/JoeSupportWiz/Assay/issues/new/choose). [Contributing](CONTRIBUTING.md) says how the project works.

## Licence and thanks

The source is here to read. It isn’t open source: [all rights are reserved](LICENSE).

Thank you to GoldensHQ, the GoldenNugget Mobile contributors and everyone who customises their iPhone. Their work showed what people want, though none of their code is in here. [Credits](CREDITS.md).

Assay isn’t affiliated with or endorsed by Apple.
