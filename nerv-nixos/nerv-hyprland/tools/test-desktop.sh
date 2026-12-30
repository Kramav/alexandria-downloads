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
for c in kitty waybar rofi swaync-client wpctl brightnessctl hyprlock hypridle hyprsunset cliphist wl-copy grimblast satty \
         hyprpicker thunar udiskie nm-applet blueman-manager pavucontrol playerctl nwg-displays btop fastfetch tuigreet cage firefox; do
  check "$c is installed" command -v "$c"
done
echo "-- Session"
for u in nerv-wall nerv-bar swaync nerv-idle nerv-clipboard nerv-usb nerv-network; do check "$u is running" unit "$u"; done
check "Hyprland has no settings errors" bash -c '[ -z "$(hyprctl configerrors | tr -d "[:space:]")" ]'
check "wall is on the background layer" bash -c 'hyprctl layers | grep -q nerv-wall'
check "bar is on screen" bash -c 'hyprctl layers | grep -q waybar'
check "Return belongs to your programs while no alarm is large" wall_says "s['returns'] == False or s['ring']"
check "the wall answers permission questions" wall_says "s['agent']"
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
calm='"disks":[{"name":"/","use":0.5}],"heat":50,"battery":{"level":80,"draining":true},"failed":[],"waits":[0,0,0]'
check "real readings are complete" bash -c 'nerv-sense --once | python3 -c "import json,sys; s=json.load(sys.stdin); assert s[\"threads\"] and 0 < s[\"mem\"] < 1 and s[\"disks\"] and s[\"firewall\"] in (True, False) and all(p[\"bytes\"] > 0 for p in s[\"programs\"]) and len(s[\"programs\"]) >= 3"'
check "key counter is running" systemctl is-active -q nerv-keys
check "key counter gives one number and nothing else" bash -c 'grep -qxE "[0-9]+" /run/nerv-keys/count && [ "$(ls /run/nerv-keys)" = count ]'
check "you cannot read the keyboard yourself" bash -c '! head -c1 /dev/input/event0'
alarm() { sense "{$calm,$2}" | json "[a['id'] for a in s['alarms']] == $3 and [a['id'] for a in s['warnings']] == ${4:-[]}"; }
check "calm readings give nothing" alarm x '"x":0' '[]'
check "disk at 96% gives one alarm" alarm x '"disks":[{"name":"/","use":0.965}]' "['disk /']"
check "disk at 95% gives a warning, no alarm" alarm x '"disks":[{"name":"/","use":0.955}]' '[]' "['soft disk /']"
check "disk at 90% gives nothing" alarm x '"disks":[{"name":"/","use":0.905}]' '[]'
check "processor at 99 degrees for a moment gives a warning, no alarm" alarm x '"heat":99' '[]' "['soft heat']"
slows='"faults":[null,null,{"kind":"meltdown","red":true,"much":0.5,"count":3,"file":"PROCESSOR"}]'
check "a chip that really slows down gives an alarm at once" alarm x "\"heat\":88,$slows" "['heat']"
check "processor at 85 degrees gives nothing" alarm x '"heat":85' '[]'
check "battery at 10% gives one alarm" alarm x '"battery":{"level":10,"draining":true}' "['battery']"
check "battery at 11% gives a warning, no alarm" alarm x '"battery":{"level":11,"draining":true}' '[]' "['soft battery']"
check "battery at 21% gives nothing" alarm x '"battery":{"level":21,"draining":true}' '[]'
check "battery at 9% on the charger gives nothing" alarm x '"battery":{"level":9,"draining":false}' '[]'
check "failed service gives one warning" alarm x '"failed":["demo"]' '[]' "['service demo']"
check "lost network gives one warning" alarm x '"lost":"wlan0"' '[]' "['network']"
check "firewall off gives one warning" alarm x '"firewall":false' '[]' "['firewall']"
check "6 programs in line for each core give one alarm" alarm x '"queue":{"line":6.2}' "['cores']"
check "3.9 programs in line give nothing" alarm x '"queue":{"line":3.9}' '[]'
magi() { sense "{$calm,\"load\":{\"mem\":$1,\"gpu\":$1,\"cpu\":$1}}" | json "s['magi'] == ['$2'] * 3 and s['alarms'] == []"; }
check "MAGI are green at 74%" magi 0.74 low
check "MAGI are yellow at 75%" magi 0.75 high
check "MAGI are still yellow at 89%" magi 0.89 high
check "MAGI are red at 90%" magi 0.90 full
check "MAGI are red at 100%, and that is no alarm" magi 1 full
waits() { sense "{$calm,\"load\":{\"mem\":0.1,\"gpu\":0.1,\"cpu\":0.1},\"waits\":$1}" | json "s['magi'] == $2"; }
check "a block is red when programs wait, also at 10%" waits '[1.1, 0, 1.1]' "['full', 'low', 'full']"
check "a short wait changes nothing" waits '[0.9, 0.9, 0.9]' "['low', 'low', 'low']"
check "a drive that holds up programs: CASPER says so" bash -c "echo '{$calm,\"load\":{\"mem\":0.1,\"gpu\":0.1,\"cpu\":0.1},\"waits\":[0,1.1,0]}' > $tmp/fake.json; NERV_FAKE=$tmp/fake.json nerv-sense --once | grep -q 'DRIVE WAITS'"
urgent() { sense "{$calm,$1}" | json "(lambda a: [a.get('code'), a.get('advice', ''), a.get('act', [])] == $2)((s['alarms'] + s['warnings'])[0])"; }
check "disk alarm: percent, and Solve knows the disk" urgent '"disks":[{"name":"/","use":0.965}]' "['96', 'Solve', ['solve', 'disk', '/']]"
check "battery alarm: Solve" urgent '"battery":{"level":9,"draining":true}' "['9', 'Solve', ['solve', 'battery']]"
check "network warning: network menu" urgent '"lost":"wlan0"' "[None, 'NETWORK MENU', ['network']]"
bar() { sense "{$calm,$1}" | json "s['signals'] == $2"; }
check "bar: calm shows no name" bar '"heat":50' '[]'
check "bar: a warning is yellow" bar '"heat":88' "[['HEAT 88 °C', 'yellow']]"
check "bar: its alarm turns the same name red" bar "\"heat\":97,$slows" "[['HEAT 97 °C', 'red']]"
check "bar: two failed services" bar '"failed":["a","b"]' "[['A FAILED', 'yellow'], ['B FAILED', 'yellow']]"
for w in "disk /" battery "heat code" memory drive graphics "cores code"; do
  check "Solve gives ways for: $w" bash -c "nerv-solve $w | python3 -c 'import json,sys; w=json.loads(sys.stdin.readline())[\"ways\"]; assert 1 < len(w) <= 4 and all(x[\"name\"] for x in w)'"
done
check "Solve refuses an unknown word" bash -c '! nerv-solve nonsense'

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
  for v in halfway amber orange; do
    nerv-ctl frame $v >/dev/null; t=orange-$v; [ $v = orange ] && t=orange
    line=$(python3 -c "import json; print(json.load(open('/etc/nerv/themes/$t.json'))['line'])")
    check "frame $v ($line): the wall" wall_says "s['frame'] == '$line'"
    check "frame $v: theme link" test "$(readlink "$state/look")" = "/etc/nerv/look/$t"
    check "frame $v: terminal colors" grep -q "$line" "$state/look/kitty.conf"
    check "frame $v: window border" bash -c 'hyprctl getoption general.col.active_border | grep -qi "$0"' "${line#?}"
    check "frame $v: window theme" bash -c 'dconf read /org/gnome/desktop/interface/gtk-theme | grep -q "$0"' "'Nerv-$t'"
  done
  for _ in 1 2 3 4 5 6 7 8 9; do nerv-ctl frame toggle >/dev/null; done      # more restarts than systemd allows
  check "frame toggle: nine steps come back to orange" wall_says "s['frame'] == '$line'"
  check "the three frame colors differ" test "$(cat /etc/nerv/themes/orange*.json | grep -o '"line":"[^"]*"' | sort -u | wc -l)" = 3
  for v in off on; do nerv-ctl glass $v >/dev/null; check "glass $v reaches the wall" wall_says "s['glass'] == ('$v' == 'on')"; done
  nerv-ctl dim 35 >/dev/null; check "dim reaches the terminal settings" grep -qx "background_opacity 0.35" "$state/glass.conf"
  nerv-ctl behind 40 >/dev/null; check "brightness behind windows reaches the wall" wall_says "s['behind'] == 0.4"
  check "101 percent is refused" bash -c '! nerv-ctl dim 101'
  for v in chinese japanese; do nerv-ctl script $v >/dev/null; check "characters change to $v" wall_says "s['script'] == '$v'"; done
  for v in cells serif; do nerv-ctl clock $v >/dev/null; check "clock changes to $v" wall_says "s['clock'] == '$v'"; done
  nerv-ctl look orange >/dev/null; nerv-ctl lines auto >/dev/null; check "lines auto: none in orange" wall_says "s['look'] == 'orange' and not s['lines']"
  nerv-ctl lines toggle >/dev/null; check "lines toggle: orange gets them" wall_says "s['look'] == 'orange' and s['lines']"
  nerv-ctl look amber >/dev/null; nerv-ctl lines toggle >/dev/null; check "lines toggle: amber loses them" wall_says "s['look'] == 'amber' and not s['lines']"
  nerv-ctl lines auto >/dev/null; check "lines auto: amber has them" wall_says "s['look'] == 'amber' and s['lines']"
  nerv-ctl look orange >/dev/null
  nerv-ctl heat.after 45 >/dev/null; check "a limit reaches the sensor and the wall" wall_says "s['options']['heat.after'] == 45"
  check "it is written down" grep -q '"heat.after": 45' "$state/settings.json"
  nerv-ctl heat.after start >/dev/null; check "the start value is not written down" bash -c "! grep -q heat.after '$state/settings.json'"
  check "a limit outside its range is refused" bash -c '! nerv-ctl heat.after 9999'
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
  for u in nerv-wall nerv-bar swaync; do check "$u still runs after the switches" unit "$u"; done
fi
echo; echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
