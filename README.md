# agent-speak

Speaks a short message on macOS when Claude Code or Codex finishes a response, using Apple's built-in text to speech.

You hear the agent's name and the first sentence of its reply, for example "Claude: Tests pass on v1.2.3 now". Code blocks, headings, tables and link addresses are skipped.

## Install

You need macOS, [`jq`](https://jqlang.org) (`brew install jq` if you don't have it), and Claude Code, Codex or both.

```sh
gh repo clone kwanLeeFrmVi/agent-speak
cd agent-speak
./install.sh
```

**Codex needs one more step.** It ignores new hooks until you approve them: run `codex`, type `/hooks`, and trust the Stop hook that ends in `agent-speak Codex`.

Sessions that are already open may need a restart.

To update, run `git pull && ./install.sh`. Your settings are kept.

## Settings

Edit `~/.config/agent-speak/config`. Changes apply from the next message.

| Setting | Default | Meaning |
| --- | --- | --- |
| `volume` | `0.5` | `0` is silent, `1` is full system volume |
| `speed` | `190` | Words per minute |
| `max_chars` | `140` | Longest message to speak, in characters |
| `voice` | empty | A name from `say -v '?'`; empty uses the system voice |
| `vietnamese_voice` | `Linh (Vietnamese (Vietnam))` | Used when a reply contains Vietnamese letters |

## How it works

The installer copies `agent-speak` to `~/.local/bin` and adds a `Stop` hook to `~/.claude/settings.json` and `~/.codex/hooks.json`. It keeps your other hooks and backs up a file before changing it.

Speech runs in the background, so agents don't wait for it. If several finish together, they speak one at a time. Everything runs on your Mac.

To see what would be spoken without playing it:

```sh
echo '{"last_assistant_message":"Tests pass."}' | AGENT_SPEAK_DRY=1 ./agent-speak Claude
```

## Uninstall

```sh
./install.sh --uninstall
```

This removes the hooks and the script, and keeps your settings file.
