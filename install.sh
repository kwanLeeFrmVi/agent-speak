#!/bin/bash
# Usage: ./install.sh              install or update
#        ./install.sh --uninstall  remove the hooks and script (keeps your config)
set -euo pipefail

src=$(cd "$(dirname "$0")" && pwd)
bin="$HOME/.local/bin/agent-speak"
config="$HOME/.config/agent-speak/config"
claude="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
codex="${CODEX_HOME:-$HOME/.codex}"

[ "$(uname)" = Darwin ] || { echo "agent-speak needs macOS." >&2; exit 1; }
command -v jq >/dev/null || { echo "jq is required: brew install jq" >&2; exit 1; }

# edit_json <file> <jq args...>: writes only if the result differs, after a backup
edit_json() {
  local file=$1 old new; shift
  if [ -s "$file" ]; then old=$(cat "$file"); else old='{}'; fi
  new=$(jq "$@" <<<"$old") || { echo "Could not update $file; left unchanged." >&2; exit 1; }
  [ "$(jq -S . <<<"$old")" = "$(jq -S . <<<"$new")" ] && return
  [ ! -s "$file" ] || cp -p "$file" "$file.agent-speak.bak"
  printf '%s\n' "$new" > "$file"
  echo "Updated $file"
}

add_hook() {
  edit_json "$1" --arg c "$bin $2" '
    if any(.hooks.Stop[]?.hooks[]?; .command == $c) then .
    else .hooks.Stop += [{hooks: [{type: "command", command: $c, timeout: 10}]}] end'
}

remove_hook() {
  [ -s "$1" ] || return 0
  edit_json "$1" --arg c "$bin $2" '
    if any(.hooks.Stop[]?.hooks[]?; .command == $c) then
      .hooks.Stop |= (map(.hooks |= map(select(.command != $c))) | map(select(.hooks != [])))
      | if .hooks.Stop == [] then del(.hooks.Stop) else . end
      | if .hooks == {} then del(.hooks) else . end
    else . end'
}

case "${1:-}" in
  --uninstall)
    remove_hook "$claude/settings.json" Claude
    remove_hook "$codex/hooks.json" Codex
    rm -f "$bin" "$bin-siri.swift"
    echo "Uninstalled. Your settings are still in $config"
    exit ;;
  '') ;;
  *) echo "Usage: ./install.sh [--uninstall]" >&2; exit 2 ;;
esac

[ -d "$claude" ] || [ -d "$codex" ] || { echo "Found neither Claude Code nor Codex." >&2; exit 1; }

mkdir -p "$(dirname "$bin")" "$(dirname "$config")"
install -m 755 "$src/agent-speak" "$bin"
install -m 644 "$src/agent-speak-siri.swift" "$bin-siri.swift"
[ -e "$config" ] || cp "$src/config.example" "$config"

[ ! -d "$claude" ] || add_hook "$claude/settings.json" Claude
if [ -d "$codex" ]; then
  add_hook "$codex/hooks.json" Codex
  echo "Codex: if you have not approved the hook yet, run codex, type /hooks, and trust: $bin Codex"
fi
echo "Installed. Volume, speed and voice: $config"
