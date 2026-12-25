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
| `speed` | `190` | Words per minute; Siri voices ignore it |
| `max_chars` | `140` | Longest message to speak, in characters |
| `voice` | empty | Voices to try in order, separated by `\|`; empty uses the system voice |
| `vietnamese_voice` | `Linh (Vietnamese (Vietnam))` | The same, for replies that contain Vietnamese letters |

### Better voices

The voices that come with macOS are basic. Apple's free Premium and Enhanced voices sound more natural:

1. Open **System Settings > Accessibility > Read & Speak** and find **System Voice**.
2. Open its voice list and download a voice, such as **Zoe (Premium)** or **Ava (Premium)** for US English. You don't need to select it as your System Voice.
3. Run `say -v '?'` to get its exact name, then set it in the config:

```ini
voice = Zoe (Premium)
```

### Siri voices

`say` can't use Siri voices, so these need extra tools and rely on private or undocumented parts of macOS that an update could break. List a fallback after each one, separated by `|`.

**Your customized Siri voice** (macOS 27, with the Pace and Expressivity sliders) uses [siri-tts-cli](https://github.com/maximilianromer/siri-tts-cli). It follows the voice you pick in **System Settings > Siri > Voice**.

```sh
git clone --branch v2.0.0 https://github.com/maximilianromer/siri-tts-cli
cd siri-tts-cli
swift build -c release -Xlinker -undefined -Xlinker dynamic_lookup
cp "$(swift build -c release --show-bin-path)/siri-tts" ~/.local/bin/
codesign --force --sign - ~/.local/bin/siri-tts
```

The `-Xlinker` options work around a link error with the macOS 27.3 SDK. Without that error, its Homebrew formula works too.

```ini
voice = siri | Zoe (Premium)
```

macOS refuses the expressive voice at times, such as when it reports critical memory pressure. You then hear the older version of the same voice.

**Other Siri voices**, including Vietnamese, need only Xcode or its command line tools. Use the voice's id:

```ini
vietnamese_voice = com.apple.ttsbundle.gryphon-neural_vi-VN-B_vi-VN_premium | Linh (Vietnamese (Vietnam))
```

To list the ids of the Siri voices installed on your Mac:

```sh
echo 'import AVFoundation
for v in AVSpeechSynthesisVoice.speechVoices() where v.identifier.contains("siri") || v.identifier.contains("gryphon") { print(v.language, v.name, v.identifier) }' > /tmp/voices.swift && swift /tmp/voices.swift
```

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
