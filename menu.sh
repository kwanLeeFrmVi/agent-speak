# The settings menu, sourced by install.sh. Every change is saved at once.
# Written for the bash 3.2 that macOS ships.

can_show_menu() { [ -t 1 ] && [ "${TERM:-dumb}" != dumb ] && (: </dev/tty) 2>/dev/null; }

# get <key>: the value in your config, or else the default in config.example
get() { sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*(.*[^[:space:]])?[[:space:]]*$/\1/p" "$src/config.example" "$config" | tail -n 1; }

# put <key> <value>: keeps the rest of the file, including comments
put() {
  local new
  new=$(KEY=$1 VALUE=$2 perl -ne '
    $found = 1 if s/^\s*\Q$ENV{KEY}\E\s*=.*/$ENV{KEY} = $ENV{VALUE}/; chomp; print "$_\n";
    END { print "$ENV{KEY} = $ENV{VALUE}\n" if !$found }' "$config")
  printf '%s\n' "$new" > "$config"
}

toggle() { if [ "$(get "$1")" = off ]; then put "$1" on; else put "$1" off; fi; }

# step <key> <amount> <min> <max>
step() { put "$1" "$(perl -e '($v, $by, $min, $max) = @ARGV; $v += $by; printf "%g", $v < $min ? $min : $v > $max ? $max : $v' -- "$(get "$1")" "$2" "$3" "$4")"; }

read_key() {
  local k rest=
  key=
  IFS= read -rsn1 k || { key=back; return 0; }
  case $k in
    $'\033')
      IFS= read -rsn2 -t 1 rest || true
      case $rest in
        '[A'|OA) key=up ;; '[B'|OB) key=down ;; '[C'|OC) key=right ;; '[D'|OD) key=left ;; '') key=back ;;
      esac ;;
    $'\003') exit 130 ;;
    ''|' ') key=enter ;;
    k) key=up ;; j) key=down ;; l) key=right ;; h) key=left ;; q) key=back ;;
  esac
}

# line <selected: 1 or 0> <text>
line() { if [ "$1" = 1 ]; then printf '\033[7m > %s \033[0m\033[K\n' "$2"; else printf '   %s\033[K\n' "$2"; fi; }

voice_label() { case $1 in siri) echo 'Your Siri voice' ;; '') echo 'System voice' ;; *) printf '%s\n' "${1%% |*}" ;; esac; }

# pick_voice <key> <title> <fallback> [language]
pick_voice() {
  local values=() labels=() current i=0 top=0 rows size value label
  printf '\033[H\033[J\033[1m%s\033[0m\n\nLooking for voices...' "$2"
  current=$(get "$1")
  while IFS='|' read -r value label; do
    # Siri voice ids can stop working, so keep the default voice behind them.
    case $value in com.apple.*) value="$value | $3" ;; esac
    [ "$value" != "$current" ] || i=${#values[@]}
    values+=("$value"); labels+=("$label")
  done < <(
    printf 'siri|Your Siri voice\n|System voice\n'
    swift - "${4:-}" 2>/dev/null <<'SWIFT' || true
import AVFoundation
for v in AVSpeechSynthesisVoice.speechVoices().sorted(by: { ($0.language, $0.name) < ($1.language, $1.name) })
where (v.identifier.contains("siri") || v.identifier.contains("gryphon")) && v.language.hasPrefix(CommandLine.arguments.last ?? "") {
    print("\(v.identifier)|Siri: \(v.name), \(v.language)")
}
SWIFT
    say -v '?' | sed -nE "s/^(.*[^ ]) +(${4:-[a-z]+}_[A-Za-z0-9_]+) +#.*/\1|\1, \2/p" | sort -u
  )
  # Keep a value written by hand in the list, selected.
  if [ "${values[$i]}" != "$current" ]; then
    i=${#values[@]}; values+=("$current"); labels+=("$current")
  fi
  while :; do
    size=$(stty size); rows=$(( ${size% *} - 5 )); [ "$rows" -ge 1 ] || rows=15
    [ "$i" -ge "$top" ] || top=$i
    [ "$i" -lt $((top + rows)) ] || top=$((i - rows + 1))
    printf '\033[H\033[1m%s\033[0m\033[K\n\033[K\n' "$2"
    for ((n = top; n < top + rows && n < ${#values[@]}; n++)); do line $((n == i)) "${labels[$n]}"; done
    printf '\033[K\n\033[2mUp/Down move   Enter choose   Esc back\033[0m\033[J'
    read_key
    case $key in
      up) i=$(( (i + ${#values[@]} - 1) % ${#values[@]} )) ;;
      down) i=$(( (i + 1) % ${#values[@]} )) ;;
      enter) put "$1" "${values[$i]}"; return ;;
      back) return ;;
    esac
  done
}

# hear <text>: has no hook event, so it plays even when everything is off
hear() { jq -n --arg t "$1" '{last_assistant_message: $t}' | "$bin" Test; }

close_menu() { stty "$saved_tty"; printf '\033[?7h\033[?25h\033[?1049l'; }

menu() {
  local items=() i=0 n item text by
  exec </dev/tty
  [ ! -d "$claude" ] || items+=(claude)
  [ ! -d "$codex" ] || items+=(codex)
  items+=(finished approvals volume speed max_chars voice vietnamese_voice hear hear_vi uninstall quit)

  saved_tty=$(stty -g)
  trap close_menu EXIT
  # bash 3.2 delays a Ctrl-C trap until the next key, so read Ctrl-C as a key instead.
  # `read` turns -isig back off, so unset the characters.
  stty -echo -icanon min 1 time 0 intr undef quit undef susp undef
  printf '\033[?1049h\033[?25l\033[?7l'    # separate screen, no cursor, no wrapping

  while :; do
    printf '\033[H\033[1magent-speak\033[0m\033[K\n\033[K\n'
    for ((n = 0; n < ${#items[@]}; n++)); do
      item=${items[$n]}
      case $item in
        claude) text="Claude Code          $(get claude)" ;;
        codex) text="Codex                $(get codex)" ;;
        finished) text="Finished responses   $(get finished)" ;;
        approvals) text="Approval requests    $(get approvals)" ;;
        volume) text="Volume               < $(perl -e 'printf "%.0f", 100 * shift' -- "$(get volume)")% >" ;;
        speed) text="Speed                < $(get speed) words a minute >  (not for Siri voices)" ;;
        max_chars) text="Message length       < $(get max_chars) characters >" ;;
        voice) text="Voice                $(voice_label "$(get voice)")" ;;
        vietnamese_voice) text="Vietnamese voice     $(voice_label "$(get vietnamese_voice)")" ;;
        hear) printf '\033[K\n'; text='Hear it' ;;
        hear_vi) text='Hear it in Vietnamese' ;;
        uninstall) text='Uninstall' ;;
        quit) text='Quit' ;;
      esac
      line $((n == i)) "$text"
    done
    printf '\033[K\n\033[2mUp/Down move   Left/Right adjust   Enter change   q quit\nChanges are saved at once and apply from the next message.\033[0m\033[J'

    read_key
    item=${items[$i]}
    case $key in
      up) i=$(( (i + ${#items[@]} - 1) % ${#items[@]} )) ;;
      down) i=$(( (i + 1) % ${#items[@]} )) ;;
      back) return ;;
      left|right)
        by=; [ "$key" = right ] || by=-
        case $item in
          claude|codex|finished|approvals) toggle "$item" ;;
          volume) step volume "${by}0.1" 0 1 ;;
          speed) step speed "${by}10" 80 400 ;;
          max_chars) step max_chars "${by}10" 20 300 ;;
        esac ;;
      enter)
        case $item in
          claude|codex|finished|approvals) toggle "$item" ;;
          voice) pick_voice voice Voice siri ;;
          vietnamese_voice) pick_voice vietnamese_voice 'Vietnamese voice' 'Linh (Vietnamese (Vietnam))' vi ;;
          hear) hear 'This is how your agents sound.' ;;
          hear_vi) hear 'Đây là giọng nói của bạn.' ;;
          uninstall)
            printf '\033[H\033[J\033[1mUninstall agent-speak?\033[0m\n\nYour settings are kept in case you reinstall.\n\nPress y to uninstall, or any other key to go back.'
            IFS= read -rsn1 key || key=
            if [ "$key" = y ] || [ "$key" = Y ]; then
              close_menu; trap - EXIT
              uninstall
              return
            fi ;;
          quit) return ;;
        esac ;;
    esac
  done
}
