#!/bin/bash
# What Overtake needs from the Omarchy around it, on 4.5 and 4.6: its file
# manager (Nautilus, then Files), its own Dock (off while the mode is on, then
# back as it was), and its title bars and browser rule.
source "$(dirname "$0")/lib.sh"
cd "$REPO"
H="$T/home"; make_home "$H"; O="$H/.local/bin/overtake"
SJ="$H/.config/omarchy/shell.json"; SAVED="$H/.local/state/overtake/omarchy-dock.json"
run() { sbx "$H" "$@" >"$T/log" 2>&1 || { cat "$T/log"; fail "$*"; }; }
dock() { jq -c '.dock' "$SJ"; }
set_dock() { jq "$1" "$SJ" >"$T/s.json" && cat "$T/s.json" >"$SJ"; }
run ./install.sh --yes

# ---------- Omarchy's Dock ----------
off_and_back() {  # off_and_back <what> <jq filter setting it up>
  local before
  set_dock "$2"; before=$(jq -cS 'del(.bar, .plugins)' "$SJ")
  run "$O" on
  [[ $(jq -r '.dock.visibility' "$SJ") == off ]] || fail "$1: Omarchy's Dock stayed on with the mode: $(dock)"
  [[ $(jq -cS '(.dock // {}) | del(.visibility)' "$SJ") == "$(jq -cS '(.dock // {}) | del(.visibility)' <<<"$before")" ]] || fail "$1: more than the visibility changed: $(dock)"
  run "$O" off
  [[ $(jq -cS 'del(.bar, .plugins)' "$SJ") == "$before" ]] || fail "$1: came back as $(dock), was $before"
  [[ ! -e $SAVED ]] || fail "$1: the saved Dock was left behind"
}
off_and_back "no dock of your own" 'del(.dock)'
off_and_back "no visibility set" '.dock = {position: "left", pinned: ["folio"]}'
off_and_back "always" '.dock = {visibility: "always", pinned: []}'
off_and_back "off already" '.dock = {visibility: "off"}'
off_and_back "autohide, from before there was a visibility" '.dock = {autohide: true}'
pass "Omarchy's Dock is off while the mode is on, and back exactly as it was after"

set_dock '.dock = {visibility: "hidden"}'; run "$O" on
set_dock '.dock.visibility = "always"'
run "$O" resume; run "$O" fix-bar
[[ $(jq -r '.dock.visibility' "$SJ") == always ]] || fail "a Dock you turned on with the mode on was turned off again"
run "$O" off
[[ $(jq -r '.dock.visibility' "$SJ") == always ]] || fail "a visibility you chose meanwhile was replaced: $(dock)"
pass "a visibility you choose while the mode is on stays"

set_dock '.dock = {visibility: "hidden"}'; run "$O" on
rm -f "$SAVED"; set_dock '.dock.visibility = "hidden"'   # (as after an update from 4.5 with the mode on)
run "$O" resume
[[ $(jq -r '.dock.visibility' "$SJ") == off ]] || fail "a Dock that came with an Omarchy update stayed on after login"
run "$O" off
[[ $(jq -r '.dock.visibility' "$SJ") == hidden ]] || fail "that Dock didn't come back: $(dock)"
pass "a Dock that comes with an Omarchy update goes at the next login, and comes back"

set_dock 'del(.dock)'; stub omarchy-dock 'exit 1'
run "$O" on
jq -e 'has("dock") | not' "$SJ" >/dev/null || fail "an Omarchy without that setting got one: $(dock)"
[[ ! -e $SAVED ]] || fail "something was saved for an Omarchy without that setting"
run "$O" off; stub omarchy-dock
pass "an Omarchy whose Dock has no such setting (4.5) is left alone"

# ---------- Its file manager ----------
# Each test has a PATH with one file manager or none (this machine's are elsewhere on it).
BIN="$T/bin"; mkdir -p "$BIN"
for c in bash env mkdir dirname readlink cat jq flock stat id date chmod; do ln -s "$(command -v "$c")" "$BIN/$c"; done
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >"%s/opened"\n' "$T" >"$BIN/uwsm-app"; chmod +x "$BIN/uwsm-app"
opens() {  # opens <the command expected> <files' arguments...>
  local want=$1; shift
  rm -f "$T/opened"
  env -i HOME="$H" XDG_RUNTIME_DIR="$T/run" PATH="$BIN" "$O" files "$@" >"$T/log" 2>&1 || { cat "$T/log"; fail "overtake files $*"; }
  [[ $(cat "$T/opened" 2>/dev/null) == "$want" ]] || fail "overtake files $*: ran '$(cat "$T/opened" 2>/dev/null)', not '$want'"
}
opens "-- xdg-open $H"
opens "-- xdg-open $H/My Files" "$H/My Files"
ln -s /bin/true "$BIN/nautilus"
opens "-- nautilus --new-window"
opens "-- nautilus --new-window $H/My Files" "$H/My Files"
opens "-- nautilus --new-window trash:///" trash
ln -s /bin/true "$BIN/folio"
opens "-- folio"
opens "-- folio $H/My Files" "$H/My Files"
[[ ! -e $H/.local/share/Trash ]] || fail "(setup) there's a trash already"
opens "-- folio $H/.local/share/Trash/files" trash
[[ $(stat -c %a "$H/.local/share/Trash" "$H/.local/share/Trash/files" | sort -u) == 700 ]] || fail "a new trash isn't owner-only: $(stat -c '%a %n' "$H/.local/share/Trash"{,/files})"
touch "$H/.local/share/Trash/files/kept"; chmod 750 "$H/.local/share/Trash"
opens "-- folio $H/.local/share/Trash/files" trash
[[ -e $H/.local/share/Trash/files/kept && $(stat -c %a "$H/.local/share/Trash") == 750 ]] || fail "a trash you have was changed"
pass "overtake files opens Files, Nautilus or your folder app: home, a folder, or the Recycle Bin"

grep -qx 'Exec=overtake files trash' "$H/.local/share/applications/overtake-trash.desktop" || fail "the Recycle Bin app doesn't open through overtake files"
if grep -rn 'nautilus' plugins hypr config install.sh | grep -v '^plugins/overtake.taskbar/FilesApp.qml:' | grep -vi 'org.gnome.Nautilus"* *$'; then
  fail "something runs Nautilus itself, not overtake files"
fi
for f in config/desktop-icons.txt config/dock-pinned.txt config/start-pinned.txt; do
  grep -qE '^files( |$)' "$f" || fail "$f doesn't have the file manager"
done
pass "everything that opens a folder goes through overtake files"

# Super+` is Studio's next window of this app, not Omarchy's Quake console too
# (bound by the key's name in 4.5, its code in 4.6).
for key in grave code:49; do
  grep -qF "hl.unbind(\"SUPER + $key\")" hypr/overtake-studio.lua || fail "Studio leaves Omarchy's SUPER + $key on"
done
pass "Studio takes Super+\` over from 4.5 and 4.6"

# ---------- Its title bars and browser rule ----------
# (run with a small stand-in for Hyprland's Lua, where there's a lua)
LUA=$(command -v lua lua5.4 lua5.5 luajit 2>/dev/null | head -1 || true)
if [[ -n $LUA ]]; then
  cat >"$T/run.lua" <<'L'
local handlers, set, rules = {}, {}, {}
local any = setmetatable({}, { __index = function(t) return t end, __call = function(t) return t end })
hl = setmetatable({
  plugin = arg[2] == "bars" and { hyprbars = {} } or {},
  on = function(name, f) handlers[#handlers + 1] = { name, f } end,
  config = function(c) set[#set + 1] = c end,
}, { __index = function() return any end })
o = setmetatable({ window = function(match, rule) rules[#rules + 1] = { match, rule } end }, { __index = function() return any end })
local real = dofile
dofile = function() end   -- (the look's own file)
real(arg[1])
local function off(list)
  for _, c in ipairs(list) do if c.plugin and c.plugin.hyprbars and c.plugin.hyprbars.enabled == false then return true end end
  return false
end
assert(not off(set), "title bars set while the file loads, before Omarchy's own line")
for _, h in ipairs(handlers) do if h[1] == "config.reloaded" then h[2]() end end
assert(off(set) == (arg[2] == "bars"), "title bars after the whole config is loaded")
local every, browser
for i, r in ipairs(rules) do
  if r[1] == ".*" and r[2].float then every = i end
  if type(r[1]) == "table" and r[1].tag == "chromium-based-browser" and r[2].float then browser = i end
end
assert(every and browser and browser > every, "browsers aren't floated by their tag")
L
  for with in bars none; do
    env -i HOME="$H" "$LUA" "$T/run.lua" hypr/overtake.lua "$with" 2>"$T/log" || { cat "$T/log"; fail "hypr/overtake.lua with $with"; }
  done
  pass "Omarchy's title bars go off once the config is loaded (nothing without them), and browsers float"
else
  echo "skipped: no lua (Omarchy's title bars and browser rule)"
fi
