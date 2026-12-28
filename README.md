# agent-speak

Speaks a short message on macOS when Claude Code or Codex finishes a response or needs your approval, using your Siri voice.

You hear the agent's name and a few words from the start of its reply, for example "Claude: Tests pass on v1.2.3 now". Code blocks, headings, tables and link addresses are skipped.

When an agent is waiting for you, you hear what it wants to do, for example "Claude needs approval: Delete the build folder". If that isn't clear, you hear the thread's title when there is one: "Claude needs approval in Fix login page". The description is written by the agent, so read the actual request before you approve it.

Claude Code sends this after about 6 seconds, so you won't hear it if you answer right away.

When Codex reviews approvals automatically (`approvals_reviewer = "auto_review"`), you don't hear them.

When a Codex agent hands work to other Codex agents, you hear only the main one finish. You still hear the others if they need your approval.

**Hear it** (GitHub mutes videos, so turn the sound on):

https://github.com/user-attachments/assets/d796671a-70f6-4f5f-b98a-4ff0db3b9d8b

## Install

You need macOS, [`jq`](https://jqlang.org) (`brew install jq` if you don't have it), and Claude Code, Codex or both.

```sh
curl -fsSL https://raw.githubusercontent.com/kwanLeeFrmVi/agent-speak/main/install.sh | bash
```

It installs agent-speak and opens a menu, where you can choose **Hear it**, turn agents on or off, change settings, or uninstall. Without a terminal, such as in a script, it installs and skips the menu.

**Codex needs one more step.** It ignores new hooks until you approve them: run `codex`, type `/hooks`, and trust the two hooks that end in `agent-speak Codex` (Stop and PermissionRequest).

Sessions that are already open may need a restart.

To update or to open the menu again, run the same command. Your settings are kept.

To read the code first, clone the repo and run `./install.sh`.

## Settings

Run the install command again to change these in the menu, or edit `~/.config/agent-speak/config`. Changes apply from the next message.

| Setting | Default | Meaning |
| --- | --- | --- |
| `claude`, `codex` | `on` | `off` silences that agent |
| `finished` | `on` | `off` silences finished responses |
| `approvals` | `on` | `off` silences approval requests |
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

## How it compares

All of these work with Claude Code and Codex on macOS. Checked on 25 December 2026 from each project's docs and, where those were unclear, its code.

| Project | What you hear | Voice | Approval alerts | Other systems | Needs |
| --- | --- | --- | --- | --- | --- |
| **agent-speak** | Agent name and the start of its reply | Your Siri voice, or any Mac voice | Claude Code, Codex | No | `jq`; Apple's command line tools for Siri voices |
| [Heard](https://github.com/heardlabs/heard) | Short summary of the work | Kokoro on your Mac, or cloud voices | Claude Code, Codex | No | Paid app after a trial, or the free engine built with Python (350 MB voice) |
| [Aloud](https://github.com/softcane/aloud) | Short summary, or the full reply on request | Kokoro on your Mac | Claude Code, Codex | No | Homebrew, Python 3.11 or 3.12; turned on per session |
| [Voxlert](https://github.com/settinghead/voxlert) | A line written by an AI model, in character | Game characters, generated on your computer | Claude Code | Windows, Linux | Node.js; a local speech server (about 8 GB for the recommended one); a model API key or local model for custom lines |
| [peon-ping](https://github.com/PeonPing/peon-ping) | Recorded game lines; can also speak the project and status | Sound packs; optional system or cloud voices | Claude Code, Codex | Windows, Linux | Python 3 (not on Windows) |
| [Code-Notify](https://github.com/mylee04/code-notify) | A fixed phrase, such as "Codex completed the task" | Mac or Windows system voice | Claude Code, if you turn it on | Windows, Linux (no voice on Linux) | Homebrew, npm or a script |

**Choose agent-speak** if you want your own Siri voice, a few words about what happened, and a small install with no account, API key or voice model to download.

**Choose another** if you want:

- Windows or Linux, or many more agents: peon-ping
- a real summary instead of the first few words: Heard or Aloud
- to talk back to your agents: Heard's paid app
- character voices: Voxlert or peon-ping
- desktop, Slack or Discord notifications: Code-Notify

Keep in mind that the default voice here relies on [a private part of macOS](#your-siri-voice), so an update could break it.

## Uninstall

Choose **Uninstall** in the menu, or run:

```sh
curl -fsSL https://raw.githubusercontent.com/kwanLeeFrmVi/agent-speak/main/install.sh | bash -s -- --uninstall
```

This removes the hooks, the script and its voice helpers. Restart any open Claude Code or Codex sessions afterwards.

It leaves these behind, all safe to delete:

- `~/.config/agent-speak`: your settings, kept in case you reinstall
- `~/.claude/settings.json.agent-speak.bak` and `~/.codex/hooks.json.agent-speak.bak`: backups of your files from before the last change

Codex also keeps its record that you trusted the hooks, in `~/.codex/config.toml`. It has no effect once the hooks are gone.

## Credits

The Siri voice helper is adapted from [siri-tts-cli](https://github.com/maximilianromer/siri-tts-cli) by Max Romer, under the [MIT license](siri/LICENSE).
