# Changelog

## 0.4.0 (9): a new interface

Every screen has been redrawn around one idea: open the real thing and show what is known about it. Solid means Assay read it, half solid means it was worked out, dashed means iOS doesn’t say. [How it’s built](docs/DESIGN_SYSTEM.md).

**New**

- Drawings made from real values: your iPhone taken apart on Home, a picture of each setting in Gild, signal strength on a ruler, profiles on a line of expiry dates, a Home Screen page that fills in as you type.
- Receipts that look like receipts. A review or a dry run is a dashed draft until something has been written and read back.
- A Scenes library with your saved looks side by side, a scene review that shows before and after, and a Paper design for exported wallpapers next to the gradient.
- A clock check that counts down the minute it needs, puts the two readings next to each other and says what the difference means. A check nobody finishes expires after ten minutes.
- A colour and a drawing for nearly every tool, from Signer preflight to the Privacy lock.
- Widgets, the Lock Screen activity and the Dynamic Island in Assay’s own colours. A tick appears only for a verified ending.

**Better**

- One main action per screen, always within reach, with the reason beside it when it can’t be used yet.
- Millennium and Pinstripe have their own type, title bars and controls. Wallpaper match keeps text readable whatever the picture. Changing the look fades the whole screen over to it.
- Large text gets a layout of its own instead of cut-off rows, and Reduce Motion stops everything that moves, leaving only short fades.
- VoiceOver reads out how something went as soon as it is known, and the page scrolls to the answer.
- With Increase Contrast on in iOS, grey text is stronger and every card and button has an edge you can see. Smart Invert leaves your pictures and colours alone.
- Canvas names the folder when two pictures in a project have the same file name.
- The Bluetooth, network and Photos requests from iOS say plainly what they’re for.
- When nobody is set up to answer in Diagnose or Alchemy, the page takes you to add a key or lets you try Demo replies. **Appearance** has your name, so you can change it or take it out.
- Builds of Assay are listed by when they were made, and long names break where the name does.

**Changed**

- Bluetooth devices are pinned by touching and holding, or with the pin button on the device page. Characteristics are read and written only after discovery, and a write says whether the device confirmed it.
- **Reset** on the network page also clears the devices and results it found. The certificate check no longer goes online for missing issuers.
- You can read the network report and the clock check’s summary word for word before you share them.
- Assay asks before you drop an unfinished scene, start a new Alchemy chat, clear a clock reading, drop a team profile you haven’t saved, or move on from a picture you’ve replaced in Canvas and not exported. On iOS 26 the question opens from the button you tapped. Leaving Canvas, the clock check or Developer team still drops what’s open there. An Alchemy chat stays until you start a new one or close Assay.
- Apple developer team is now called Developer team.
- On your own iPhone, Assay says that iOS doesn’t share its settings with apps. It used to say “not yet”, as if that would change.

**Fixed**

- A saved layout, or a scene with a layout linked to it, could freeze Assay or open as a blank page.
- With the privacy lock on, leaving Assay for a moment lost whatever was open: a clock reading, a scene you were writing, a crash report. Now it’s all still there when you unlock, and a glance at Control Centre leaves the keyboard where it was. A widget tapped while Assay is locked opens its tool afterwards.
- Switching to or from Millennium and Pinstripe did the same. It doesn’t any more, and on iOS 17 and 18 their tab bars have their own colour.
- On iOS 26 the tab you’re on stays readable. A dark card behind the tab bar used to hide its name, so pages now fade out before they reach the bar.
- Devices found on your network can be tested. iOS adds the name of the connection to their addresses, and Assay took that for an address outside your network. AirPlay speakers are listed once.
- A Bluetooth pairing request, or a look at Control Centre, no longer cuts the connection.
- An undo on the sample device still works after Assay has been closed, and a fix leaves what you’ve staged in Gild alone.
- If a file can’t be opened or saved, every page says so, and a saved backup request that is damaged can be removed.
- Alchemy suggests models you can use. Anthropic and Google had retired the old ones, and OpenAI’s end in January. Assay also leaves a model room to think first, which could use up the whole reply.
- File pickers and dialogs no longer have green buttons, a leftover from the first version.
- The title of a fix keeps the capitals of a name: “Fix: no Apple logo on restart”.
- Gild, File Vault and Engine open on what they will show. They used to change shortly after they appeared, and Gild prepared all its settings before you saw one.
- A status tick no longer appears in widgets when nothing has been checked.
- The time since your last restart counts the hours your iPhone was asleep. It used to leave them out.

**In this repository**

- A new front page, [one guide for each tool](docs/README.md), and one command that runs every check, `scripts/check.sh`.
- Concept art, films, prototypes and the first design specification moved to [`docs/archive`](docs/archive/README.md).

## 0.3.0 (8)

- Receipt history refuses to overwrite damaged or unreadable data. A write that can’t be verified stops the batch.
- AI and network checks tell your own network from carrier, public and malformed addresses.
- Added the [display preset copy](docs/features/display-preset.md), the two-reading [clock check](docs/features/clock-check.md) and the [USB backup](docs/features/usb-backup.md) handed to a Mac.
- Demo no longer shows a made-up backup or health score.
- Every pull request and every push to `main` runs the checks, with read-only access to the repository.

## 0.3.0 (7)

- Added the [layout planner](docs/features/layout-planner.md), [Palette Lab](docs/features/palette-lab.md), [scene files](docs/features/scene-files.md), [crash review](docs/features/crash-review.md) and the [test bench](docs/features/test-bench.md).
- Undo covers only verified changes from the selected engine, and refuses when a newer change or an uncertain history is in the way.
- Fold glyphs and clearer captions throughout.

## 0.3.0 (6)

- [Signet](docs/features/signet.md) reads each target’s entitlements from the program itself, and says Unknown when it can’t.
- Added [Assay builds](docs/features/assay-builds.md), preset files in [Gild](docs/features/gild.md), the [privacy lock](docs/features/setup.md#privacy-lock) and the supporter page.
- [File Vault](docs/features/file-vault.md) stores identical files once.

## 0.3.0 (3)

- Added the first clock check, [Scenes](docs/features/scenes.md) with undo, File Vault and the [Signer preflight](docs/features/signer-preflight.md).
- Added [Bluetooth](docs/features/bluetooth.md), [Local network](docs/features/network.md), Signet, [Alchemy](docs/features/alchemy.md) and [Analyse with Minis](docs/features/minis.md).
- Items that failed no longer count as verified changes, and old readings are cleared when you switch engines.
- AI keys belong to one address each and are never sent over plain HTTP.

## 0.2.0

- Every change goes through the same steps: read, show, write, read back, keep a [receipt](docs/features/diagnose.md).
- Added undo history, [Device check](docs/features/device-check.md) and Diagnose with a dry run.
- Rebuilt on iOS’s own components. Gradients, glows and shimmer are gone.

## 0.1.0

- First version: Home, Appearance with five themes, a choice of engine, and a list of what iOS shares about your iPhone.
