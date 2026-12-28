#!/bin/bash
# Usage: ./install.sh              install or update, then open the settings menu
#                                  (no menu when there is no terminal)
#        ./install.sh --uninstall  remove the hooks and script (keeps your config)
set -euo pipefail

# Run through curl, there are no files next to this script: download them and start again.
if [ ! -f "${BASH_SOURCE[0]:-}" ]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL "https://github.com/kwanLeeFrmVi/agent-speak/archive/${AGENT_SPEAK_REF:-main}.tar.gz" | tar -xz -C "$tmp" --strip-components 1
  bash "$tmp/install.sh" "$@"
  exit
fi

src=$(cd "$(dirname "$0")" && pwd)
bin="$HOME/.local/bin/agent-speak"
config="$HOME/.config/agent-speak/config"
claude="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
codex="${CODEX_HOME:-$HOME/.codex}"
. "$src/menu.sh"

[ "$(uname)" = Darwin ] || { echo "agent-speak needs macOS." >&2; exit 1; }
command -v jq >/dev/null || { echo "jq is required: brew install jq" >&2; exit 1; }

backed_up=
# edit_json <file> <jq args...>: writes only if the result differs, after a backup
edit_json() {
  local file=$1 old new; shift
  if [ -s "$file" ]; then old=$(cat "$file"); else old='{}'; fi
  new=$(jq "$@" <<<"$old") || { echo "Could not update $file; left unchanged." >&2; exit 1; }
  [ "$(jq -S . <<<"$old")" = "$(jq -S . <<<"$new")" ] && return
  case "$backed_up" in *"|$file|"*) ;; *) [ ! -s "$file" ] || cp -p "$file" "$file.agent-speak.bak" ;; esac
  backed_up="$backed_up|$file|"
  printf '%s\n' "$new" > "$file"
  echo "Updated $file"
}

# add_hook <file> <agent> <event> [matcher]
add_hook() {
  edit_json "$1" --arg c "$bin $2" --arg e "$3" --arg m "${4:-}" '
    if any(.hooks[$e][]?.hooks[]?; .command == $c) then .
    else .hooks[$e] += [(if $m == "" then {} else {matcher: $m} end) + {hooks: [{type: "command", command: $c, timeout: 10}]}] end'
}

# remove_hook <file> <agent> <event>
remove_hook() {
  [ -s "$1" ] || return 0
  edit_json "$1" --arg c "$bin $2" --arg e "$3" '
    if any(.hooks[$e][]?.hooks[]?; .command == $c) then
      .hooks[$e] |= (map(.hooks |= map(select(.command != $c))) | map(select(.hooks != [])))
      | if .hooks[$e] == [] then del(.hooks[$e]) else . end
      | if .hooks == {} then del(.hooks) else . end
    else . end'
}

# Builds the helper that renders your Siri voice.
build_siri() {
  [ "$(uname -m)" = arm64 ] && xcode-select -p >/dev/null 2>&1 || return 1
  local dir ok=0
  dir=$(mktemp -d) || return 1
  mkdir "$dir/SiriTTSService.swiftmodule"
  cp "$src/siri/SiriTTSService.swiftinterface" "$dir/SiriTTSService.swiftmodule/arm64-apple-macos.swiftinterface"
  # The SDK's copy of this private framework can lack symbols that macOS has, so look them up at run time.
  xcrun swiftc -O "$src/siri/main.swift" -I "$dir" -o "$dir/agent-speak-siri" \
    -F "$(xcrun --show-sdk-path)/System/Library/PrivateFrameworks" \
    -Xlinker -weak_framework -Xlinker SiriTTSService -Xlinker -undefined -Xlinker dynamic_lookup \
    >"$dir/log" 2>&1 && install -m 755 "$dir/agent-speak-siri" "$bin-siri" || { cat "$dir/log" >&2; ok=1; }
  rm -rf "$dir"
  return $ok
}

uninstall() {
  remove_hook "$claude/settings.json" Claude Stop
  remove_hook "$claude/settings.json" Claude Notification
  remove_hook "$codex/hooks.json" Codex Stop
  remove_hook "$codex/hooks.json" Codex PermissionRequest
  rm -f "$bin" "$bin-voice.swift" "$bin-siri" "$(dirname "$config")/lock" "$(dirname "$config")/queue"
  echo "Uninstalled. Your settings are still in $config"
}

case "${1:-}" in
  --uninstall) uninstall; exit ;;
  '') ;;
  *) echo "Usage: ./install.sh [--uninstall]" >&2; exit 2 ;;
esac

[ -d "$claude" ] || [ -d "$codex" ] || { echo "Found neither Claude Code nor Codex." >&2; exit 1; }

mkdir -p "$(dirname "$bin")" "$(dirname "$config")"
install -m 755 "$src/agent-speak" "$bin"
install -m 644 "$src/agent-speak-voice.swift" "$bin-voice.swift"
build_siri || echo "Siri voice not available (needs Apple silicon and: xcode-select --install). Using other voices."
[ -e "$config" ] || cp "$src/config.example" "$config"

if [ -d "$claude" ]; then
  add_hook "$claude/settings.json" Claude Stop
  add_hook "$claude/settings.json" Claude Notification 'permission_prompt|elicitation_dialog|elicitation_url_dialog'
fi
if [ -d "$codex" ]; then
  add_hook "$codex/hooks.json" Codex Stop
  add_hook "$codex/hooks.json" Codex PermissionRequest
  echo "Codex: if you have not approved both hooks yet (Stop and PermissionRequest), run codex, type /hooks, and trust: $bin Codex"
fi
echo "Installed. Settings: $config"
if can_show_menu; then menu; fi
