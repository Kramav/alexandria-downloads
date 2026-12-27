#!/usr/bin/env bash
# Check the NERV desktop on a running computer. Run it inside the desktop, as the normal user.
# It changes the look and clock for some seconds and then puts them back.
#   --quick   leave out the checks that change the screen
set -u
pass=0 fail=0
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
state="${XDG_STATE_HOME:-$HOME/.local/state}/nerv"
check() {   # check "text" command...
  local text=$1; shift
  if "$@" >/dev/null 2>&1; then echo "PASS  $text"; pass=$((pass + 1)); else echo "FAIL  $text"; fail=$((fail + 1)); fi
}
json() { python3 -c "import json,sys; s=json.load(sys.stdin); sys.exit(0 if ($1) else 1)"; }
ipc() { quickshell ipc -p /etc/nerv/shell/wall.qml call nerv "$@"; }
unit() { systemctl --user is-active -q "$1"; }
wall_says() { for _ in 1 2 3 4 5 6 7 8 9 10; do ipc state | json "$1" && return; sleep 0.3; done; return 1; }

echo "-- Programs"
for c in kitty waybar rofi swaync-client swayosd-client hyprlock hypridle hyprsunset cliphist wl-copy grimblast satty \
         hyprpicker thunar udiskie nm-applet blueman-manager pavucontrol playerctl nwg-displays btop fastfetch tuigreet cage firefox; do
  check "$c is installed" command -v "$c"
done
echo "-- Session"
for u in nerv-wall nerv-bar swaync nerv-osd nerv-idle nerv-clipboard nerv-usb nerv-network nerv-permission; do check "$u is running" unit "$u"; done
check "Hyprland has no settings errors" bash -c '[ -z "$(hyprctl configerrors | tr -d "[:space:]")" ]'
check "wall is on the background layer" bash -c 'hyprctl layers | grep -q nerv-wall'
check "bar is on screen" bash -c 'hyprctl layers | grep -q waybar'
check "at least 25 keys are on the key sheet" bash -c 'hyprctl binds -j | python3 -c "import json,sys; sys.exit(len([b for b in json.load(sys.stdin) if b[\"description\"]]) < 25)"'
check "lock has its own password rules" test -r /etc/pam.d/nerv-lock
for f in "Noto Serif CJK JP" "Barlow Condensed" "IBM Plex Mono" "Symbols Nerd Font"; do check "font: $f" bash -c 'fc-list : family | grep -qF "$0"' "$f"; done

check "nerv-update is installed" command -v nerv-update
echo "-- Colors live only in the two theme files"
colors() { grep -rnE '#[0-9a-fA-F]{6}\b|rgba?\([0-9]*[1-9]' "$@"; }
check "no color in shell, hypr or waybar" bash -c "! grep -rnE '#[0-9a-fA-F]{6}\b' /etc/nerv/shell/ /etc/nerv/hypr/ /etc/nerv/waybar/"
check "control: the search does find colors in the themes" colors /etc/nerv/themes/orange.json

echo "-- Readings and alarm limits"
sense() { echo "$1" > "$tmp/fake.json"; NERV_FAKE="$tmp/fake.json" nerv-sense --once; }
calm='"disks":[{"name":"/","use":0.5}],"heat":50,"battery":{"level":80,"draining":true},"failed":[]'
check "real readings are complete" bash -c 'nerv-sense --once | python3 -c "import json,sys; s=json.load(sys.stdin); assert s[\"threads\"] and 0 < s[\"mem\"] < 1 and s[\"disks\"] and len(s[\"services\"]) == 8 and len(s[\"shield\"]) == 3"'
check "key counter is running" systemctl is-active -q nerv-keys
check "key counter gives one number and nothing else" bash -c 'grep -qxE "[0-9]+" /run/nerv-keys/count && [ "$(ls /run/nerv-keys)" = count ]'
check "you cannot read the keyboard yourself" bash -c '! head -c1 /dev/input/event0'
alarm() { sense "{$calm,$2}" | json "[a['id'] for a in s['alarms']] == $3"; }
check "calm readings give no alarm" alarm x '"x":0' '[]'
check "disk at 96% gives one alarm" alarm x '"disks":[{"name":"/","use":0.965}]' "['disk /']"
check "disk at 95% gives none" alarm x '"disks":[{"name":"/","use":0.955}]' '[]'
check "processor at 96 degrees gives one alarm" alarm x '"heat":96' "['heat']"
check "processor at 95 degrees gives none" alarm x '"heat":95' '[]'
check "battery at 9% gives one alarm" alarm x '"battery":{"level":9,"draining":true}' "['battery']"
check "battery at 9% on the charger gives none" alarm x '"battery":{"level":9,"draining":false}' '[]'
check "failed service gives one alarm" alarm x '"failed":["demo"]' "['service demo']"
check "lost network gives one alarm" alarm x '"lost":"wlan0"' "['network']"
magi() { sense "{$calm,\"load\":{\"mem\":$1,\"gpu\":$2,\"cpu\":$3}}" | json "s['magi'] == $4"; }
check "MAGI are green at a calm load" magi 0.74 0.59 0.59 "['low', 'low', 'low']"
check "MAGI are orange above 75, 60 and 60%" magi 0.76 0.61 0.61 "['high', 'high', 'high']"
check "MAGI are red above 90%" magi 0.91 0.91 0.91 "['full', 'full', 'full']"
urgent() { sense "{$calm,$1}" | json "(lambda a: [a['kind'], a['code'], a.get('advice', ''), a.get('act', [])] == $2)(s['alarms'][0])"; }
check "disk alarm: band, percent, largest files" urgent '"disks":[{"name":"/","use":0.965}]' "['band', '96', 'SHOW THE LARGEST FILES', ['disk', '/']]"
check "battery alarm: advice without a key" urgent '"battery":{"level":9,"draining":true}' "['band', '9', 'CONNECT POWER', []]"
check "heat alarm without a clear cause: no advice" urgent '"heat":96,"culprit":null' "['band', '96', '', []]"
check "network alarm: strip, 101, network menu" urgent '"lost":"wlan0"' "['strip', '101', 'NETWORK MENU', ['network']]"

if [ "${1:-}" != --quick ]; then
  echo "-- Live switches, no rebuild"
  cp "$state/settings.json" "$tmp/keep.json"
  system=$(readlink /run/current-system)
  for v in amber orange; do
    nerv-ctl look $v >/dev/null
    check "wall changes to $v" wall_says "s['look'] == '$v'"
    check "theme link points to $v" test "$(readlink "$state/look")" = "/etc/nerv/look/$v"
    check "window border changes to $v" bash -c 'hyprctl getoption general.col.active_border | grep -qi "$0"' "$(python3 -c "import json; print(json.load(open('/etc/nerv/themes/$v.json'))['line'][1:])")"
    check "window theme changes to $v" bash -c 'dconf read /org/gnome/desktop/interface/gtk-theme | grep -q "$0"' "Nerv-$v"
    check "login screen copy says $v" grep -q "\"look\": \"$v\"" /var/lib/nerv/settings.json
  done
  for v in off on; do nerv-ctl glass $v >/dev/null; check "glass $v reaches the wall" wall_says "s['glass'] == ('$v' == 'on')"; done
  nerv-ctl dim 35 >/dev/null; check "dim reaches the terminal settings" grep -qx "background_opacity 0.35" "$state/glass.conf"
  nerv-ctl behind 40 >/dev/null; check "brightness behind windows reaches the wall" wall_says "s['behind'] == 0.4"
  check "101 percent is refused" bash -c '! nerv-ctl dim 101'
  for v in cells serif; do nerv-ctl clock $v >/dev/null; check "clock changes to $v" wall_says "s['clock'] == '$v'"; done
  nerv-ctl look orange >/dev/null; nerv-ctl lines auto >/dev/null; check "lines auto: none in orange" wall_says "s['look'] == 'orange' and not s['lines']"
  nerv-ctl lines toggle >/dev/null; check "lines toggle: orange gets them" wall_says "s['look'] == 'orange' and s['lines']"
  nerv-ctl look amber >/dev/null; nerv-ctl lines toggle >/dev/null; check "lines toggle: amber loses them" wall_says "s['look'] == 'amber' and not s['lines']"
  nerv-ctl lines auto >/dev/null; check "lines auto: amber has them" wall_says "s['look'] == 'amber' and s['lines']"
  nerv-ctl look orange >/dev/null
  nerv-ctl motion off >/dev/null; check "motion off reaches the wall" wall_says "not s['motion']"
  check "motion off reaches Hyprland" bash -c 'hyprctl getoption animations.enabled | grep -qE "(int: 0|false)"'
  echo '{ "look": "purple", "clock": 7' > "$state/settings.json"; sleep 1
  check "damaged file: the wall keeps the last good look" wall_says "s['look'] == 'orange'"
  check "damaged file: nerv-ctl gives the defaults" bash -c 'nerv-ctl status | grep -qE "^look +(orange|amber)$"'
  check "unknown words are refused" bash -c '! nerv-ctl look purple'
  python3 - "$tmp/keep.json" <<'P'
import json, subprocess, sys
for k, v in json.load(open(sys.argv[1])).items():
    subprocess.run(["nerv-ctl", k, str(v)], stdout=subprocess.DEVNULL)
P
  check "your own choice is back" cmp "$tmp/keep.json" "$state/settings.json"
  check "the system was not rebuilt" test "$system" = "$(readlink /run/current-system)"
  for u in nerv-wall nerv-bar swaync nerv-osd; do check "$u still runs after the switches" unit "$u"; done
fi
echo; echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
