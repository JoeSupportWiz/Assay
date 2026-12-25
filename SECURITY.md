# Security

Assay handles API keys, signing profiles and reports about your iPhone. If you find a way to expose any of them, please say so privately.

**To report a problem,** use **Report a vulnerability** on this repository’s [Security tab](https://github.com/JoeSupportWiz/Assay/security). If the button isn’t there, [open an issue](https://github.com/JoeSupportWiz/Assay/issues/new/choose) that says only that you have something to report, and wait for a reply. Don’t include details, keys, profiles, pairing records or device identifiers in an issue.

Fixes go into the latest version. Assay is a developer preview and hasn’t had an outside security review.

## Rules the code follows

- **AI keys** live only in the Keychain, on this iPhone, and aren’t in backups that move to another one. They never appear in settings, prompts, logs or exports.
- **App Store Connect keys and GitHub tokens** stay in memory while their page is open and are never saved.
- **Where requests go is fixed.** A key is sent only to the address it belongs to, over HTTPS, and never follows a redirect. Only a build download follows one, from GitHub to its own storage and without your token.
- **You read the exact text before the first message to a hosted AI.** Assay asks once for each provider, and again if you add device details or change the key or the address. Later messages go as soon as you send them. Device details are off until you turn them on, and what looks like an identifier or a key is taken out.
- **You can read a report in full before it’s shared.** Minis reports and crash summaries leave out device identifiers, names, paths and stack traces. The Bluetooth log and the network report do name the devices around you, with their IDs or addresses, so choose who gets them.
- **Every change asks first.** Bluetooth writes, developer account requests and changes to the sample device all wait for a review.
- **Files you open are untrusted.** Archives, profiles, crash reports and scenes have size limits, and anything damaged or unexpected is refused, not guessed at.
