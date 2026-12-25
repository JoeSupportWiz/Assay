# Alchemy

Asks an AI you choose about a problem. It gives advice and has no way to change your iPhone.

**Where:** **Studio → Alchemy**, and **More → AI settings**

<p align="center">
  <img src="../app-screens/70-alchemy-chat.png" width="240" alt="A question and a reply, each on its own paper.">
  <img src="../app-screens/71-alchemy-consent.png" width="240" alt="The exact text that will be sent, before it goes.">
  <img src="../app-screens/74-ai-provider.png" width="240" alt="One provider: its address, model and key.">
</p>

## Try it without a key

Turn on **Demo replies**. The answers are written in advance, start with “Demo reply” and carry a Demo stamp. Nothing is sent.

## Use your own provider

1. In **AI settings**, open a provider and add your key, or an address for one that runs on your own computer.
2. Tap **Test connection**. It sends one fixed sentence and shows how long the answer took, or why it failed.
3. Ask your question. Before the first message to a hosted provider, Assay shows the exact text and how many private items it took out. Turn on **I have read what will be sent**, then send.

| Provider | Needs |
| --- | --- |
| OpenAI, Anthropic, Google, OpenRouter | Your own API key |
| Ollama | An address on your network. No key |
| Any service that speaks OpenAI’s format | An address, a model name, and a key unless it’s on your own network |
| Minis | A local address that speaks OpenAI’s format. For the Minis app itself, use [Analyse with Minis](minis.md) |

Each page says where your words go: **Stays on this phone**, **Stays on your LAN** or **Leaves your phone**.

## What goes with each question

**With each question** shows who answers and the instructions sent alongside. **Device context** is off until you turn it on, and adds only your model and iOS version.

Assay takes out what looks like a device ID, serial number, hardware address, key, password or pairing record. That’s a safety net and it can miss things, which is why you read the text first.

## How keys are kept

- In the Keychain, on this iPhone only. Assay shows the last four characters and no more.
- Sent only as a header, only over HTTPS, and only to the address they belong to. A new address doesn’t inherit the old key, and redirects are refused.
- Never in settings, prompts, logs or exports.

Plain HTTP works only for a provider without a key, on this phone or your own network. Addresses in the shared 100.64.0.0/10 range count as outside, even on a private mesh.

## Limits

- Replies arrive whole, within a minute, or not at all.
- A chat stays until you start a new one or close Assay. It’s never saved.
- Suggested model names go out of date. Change them on the provider’s page.
- A name that points to a local address but doesn’t end in `.local` is treated as hosted. Assay asks first over HTTPS and won’t send over plain HTTP.
- Real providers haven’t been tested on CI, which has no keys.

## In the code

`App/Features/Alchemy` for the screens. In `App/Core`: `AIClient` sends, `AIPrivacy` decides what’s local and takes private items out, `AIKeychain` keeps keys and `AIDiagnosis` matches a reply to a known problem. Checks: `tests/readiness-network`.
