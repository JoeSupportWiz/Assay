# Appearance, privacy lock and widgets

<p align="center">
  <img src="../app-screens/45-appearance-light.png" width="240" alt="Six looks, each drawn as a small Home screen.">
  <img src="../app-screens/26-privacy-lock-light.png" width="240" alt="What the privacy lock covers and what it doesn’t.">
  <img src="../app-screens/98-surfaces.png" width="240" alt="The widgets and the Lock Screen activity.">
</p>

## Appearance

**More → Appearance** offers Light, Dark, or Auto to follow iOS, and three looks of their own: **Millennium**, with blue title bars from 2001, **Pinstripe**, with the gloss and stripes of 2007, and **Wallpaper match**, in five colours from your [scene](scenes.md). The app icon can match. **Greeting**, at the bottom, changes the name Home greets you with, or removes it.

Large text gets its own layout, Reduce Motion stops everything that moves and leaves only short fades, and VoiceOver reads out results as soon as they’re known.

## Privacy lock

**More → Privacy lock** asks for Face ID, Touch ID or your passcode when Assay opens or comes back. It hides Assay’s screens and its picture in the app switcher. What you had open is still there once you unlock.

It doesn’t cover files you’ve exported, widgets or other apps, and it isn’t encryption.

## Widgets, Lock Screen and Shortcuts

- The **Open a tool** widget goes on the Home Screen or the Lock Screen and opens the clock check. The medium size opens Scenes and File Vault too.
- File Vault can show its last step on the Lock Screen and in the Dynamic Island. No file names.
- On iOS 18 and later there’s an **Open Assay** control for Control Centre.
- Shortcuts has **Open Assay** and **Get Assay device summary**, which returns the iOS version, thermal state and Low Power Mode.

None of them runs anything by itself.

## Support Assay

Every tool is free. **More → Support Assay** has room for a yearly or one-off payment through the App Store. Assay isn’t on the App Store yet, so there’s nothing to buy.

## In the code

`App/DesignSystem/Theme.swift`, `App/Features/More`, `App/Features/PrivacyLock`, `App/Features/System`, `App/Features/Supporter`, `Widgets` and `SharedSurfaces`. Checks: `tests/supporter`.
