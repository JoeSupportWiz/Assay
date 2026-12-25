# Local network

Lists what announces itself on your network, times how fast it answers and reads its certificate.

**Where:** **Lab → Local network**

<p align="center">
  <img src="../app-screens/13-network-light.png" width="240" alt="Before the first look: sample devices, and a button to read and confirm.">
  <img src="../app-screens/87-network-lost.png" width="240" alt="Five attempts on one time axis, one of them lost.">
  <img src="../app-screens/88-network-expired.png" width="240" alt="A certificate that expired 40 days ago, drawn with what signed it.">
</p>

## Use it

1. **Before you start** opens the first time. Read what Assay does and doesn’t do on a network, turn on **I’m allowed to inspect this network** and tap **Continue**. If you closed it, **Review and confirm** brings it back.
2. Tap **Look for devices** and allow Local Network when iOS asks. Devices are grouped by what they’re for, such as printing or sound. One that has gone quiet stays in the list, with when it was last seen.
3. Open a device. Its address is looked up only now.
4. **Measure** connects five times and shows every attempt, including lost ones. **Read** under Certificate asks for the certificate and hangs up.
5. **Share report**, at the top, shows the whole report before it goes. It names every device found and what each one announces, and adds addresses and results for those you opened or tested. Results for an address you typed aren’t in it.

**Type an address** tests something that doesn’t announce itself. **Access → Sample devices** shows six made-up ones, and **Access → Reset** clears your confirmation and everything found. The Local Network permission itself stays in iOS Settings.

## What it won’t do

No port scanning, no password guessing, no exploits. It looks for a fixed list of 14 Bonjour service types.

Tests go to local addresses only: private and link-local IPv4 and IPv6, and `.local` names. Public, carrier and malformed addresses are refused, and so are `localhost`, `127.x.x.x` and `::1`. This iPhone’s own address on your network isn’t recognised as its own.

## How the checks work

- **Connect time** is a TCP handshake, not a ping. A closed port counts as a loss. No data is sent.
- **Certificate** opens one TLS connection, looks at the chain and always cancels, so nothing is transferred. Missing issuers are named, never downloaded. Assay says in words what’s wrong: expired, not valid yet, a weak key, signed by itself, or not trusted by this iPhone.

## Limits

- Devices that don’t use Bonjour stay invisible. iOS doesn’t give apps the ARP table, ping, hardware addresses or the network’s name.
- iOS doesn’t say whether Local Network is allowed, so “allowed” is marked as inferred.
- Results last until you leave the page or tap **Reset**. Only your confirmation is kept.
- The sample devices have been tried on CI. A real network hasn’t.

## In the code

`App/Features/Network`. Address rules live in `App/Core/LocalNetworkHost.swift`. Checks: `tests/readiness-network`.
