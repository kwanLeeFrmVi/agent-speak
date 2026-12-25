# agent-speak

Speaks a short message on macOS when Claude Code or Codex finishes a response or needs your approval, using your Siri voice.

You hear the agent's name and a few words from the start of its reply, for example "Claude: Tests pass on v1.2.3 now". Code blocks, headings, tables and link addresses are skipped.

When an agent is waiting for you, you hear "Claude needs your approval". Claude Code sends this after about 6 seconds, so you won't hear it if you answer right away.

**Hear it** (GitHub mutes videos, so turn the sound on):

https://github.com/user-attachments/assets/d796671a-70f6-4f5f-b98a-4ff0db3b9d8b

## Install

You need macOS, [`jq`](https://jqlang.org) (`brew install jq` if you don't have it), and Claude Code, Codex or both.

```sh
curl -fsSL https://raw.githubusercontent.com/kwanLeeFrmVi/agent-speak/main/install.sh | bash
```

Then hear it for yourself:

```sh
echo '{"last_assistant_message":"Your agents can talk now."}' | ~/.local/bin/agent-speak Claude
```

**Codex needs one more step.** It ignores new hooks until you approve them: run `codex`, type `/hooks`, and trust the two hooks that end in `agent-speak Codex` (Stop and PermissionRequest).

Sessions that are already open may need a restart.

To update, run the install command again. Your settings are kept.

To read the code first, clone the repo and run `./install.sh`.

## Settings

Edit `~/.config/agent-speak/config`. Changes apply from the next message.

| Setting | Default | Meaning |
| --- | --- | --- |
| `volume` | `0.5` | `0` is silent, `1` is full system volume |
| `speed` | `190` | Words per minute; Siri voices ignore it |
| `max_chars` | `60` | Longest message to speak, in characters |
| `voice` | `siri` | Voices to try in order, separated by `\|`; empty uses the system voice |
| `vietnamese_voice` | `Linh (Vietnamese (Vietnam))` | The same, for replies that contain Vietnamese letters |

### Your Siri voice

By default you hear the voice you chose in **System Settings > Siri > Voice**, including the expressive voices in macOS 27 with your Pace and Expressivity. Change it there and the next message follows.

The installer builds a small helper for this, which needs Apple silicon and Apple's command line tools (`xcode-select --install`). Without them, you hear your system voice instead. The expressive voices are reported to need an M3 or newer with at least 12 GB of memory.

Good to know:

- **It uses a private part of macOS.** Apple offers no public way to use Siri voices, and gives the expressive ones only to clients it knows, so the helper identifies itself as Apple's own `com.apple.siritts-tool`. A macOS update could stop this from working.
- **Low memory pauses the expressive voices.** You then hear an older voice. In testing, the expressive one came back by itself after about 10 minutes.

### Other voices

`voice` and `vietnamese_voice` take one or more voices to try in order, separated by `|`:

| Value | Voice |
| --- | --- |
| `siri` | Your Siri voice |
| A name from `say -v '?'` | That voice, such as `Zoe (Premium)`. Download more in **System Settings > Accessibility > Read & Speak > System voice** |
| A Siri voice id | That Siri voice, for languages the expressive voices don't cover |

For example, to use a Vietnamese Siri voice, with Linh if it isn't available:

```ini
vietnamese_voice = com.apple.ttsbundle.gryphon-neural_vi-VN-B_vi-VN_premium | Linh (Vietnamese (Vietnam))
```

To list the ids of the Siri voices installed on your Mac:

```sh
echo 'import AVFoundation
for v in AVSpeechSynthesisVoice.speechVoices() where v.identifier.contains("siri") || v.identifier.contains("gryphon") { print(v.language, v.name, v.identifier) }' > /tmp/voices.swift && swift /tmp/voices.swift
```

## How it works

The installer puts `agent-speak` and its voice helpers in `~/.local/bin` and adds two hooks each to `~/.claude/settings.json` and `~/.codex/hooks.json`: one for finished responses and one for approval requests. It keeps your other hooks and backs up a file before changing it.

Speech runs in the background, so agents don't wait for it. They never talk over each other: if several finish while one is speaking, you hear one message, such as "3 agents finished". Everything runs on your Mac.

To see what would be spoken without playing it:

```sh
echo '{"last_assistant_message":"Tests pass."}' | AGENT_SPEAK_DRY=1 ~/.local/bin/agent-speak Claude
```

## Uninstall

```sh
curl -fsSL https://raw.githubusercontent.com/kwanLeeFrmVi/agent-speak/main/install.sh | bash -s -- --uninstall
```

This removes the hooks and the script, and keeps your settings file.

## Credits

The Siri voice helper is adapted from [siri-tts-cli](https://github.com/maximilianromer/siri-tts-cli) by Max Romer, under the [MIT license](siri/LICENSE).
