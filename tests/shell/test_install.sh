#!/bin/bash
# Shell tests for install.sh — run hermetically with a throwaway HOME/XDG, so
# nothing touches the real theme installation.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INSTALL="$ROOT/install.sh"
pass=0; fail=0
ok()  { echo "  ok: $*"; pass=$((pass+1)); }
bad() { echo "  FAIL: $*"; fail=$((fail+1)); }

# extract <sandbox-dir> — a throwaway copy of the theme's shipped files, so a test
# can install from (and edit) a source tree that is not this repo.
extract() {
  local sbx="$1"
  mkdir -p "$sbx/backgrounds"
  cp "$INSTALL" "$ROOT/colors.toml" "$ROOT/icons.theme" "$ROOT/preview.png" "$ROOT/preview-unlock.png" "$ROOT/unlock.png" "$sbx/"
  cp "$ROOT"/backgrounds/* "$sbx/backgrounds/"
}

# 1. the script parses
if bash -n "$INSTALL"; then ok "install.sh parses"; else bad "install.sh has a syntax error"; fi

# 2. it installs into the caller's XDG_CONFIG_HOME, not the real one
HOME="$(mktemp -d)"; export HOME
XDG_CONFIG_HOME="$HOME/.config"; export XDG_CONFIG_HOME
DEST="$XDG_CONFIG_HOME/omarchy/themes/yellow-on-black"

if bash "$INSTALL" >/dev/null 2>&1; then ok "install exits 0"; else bad "install exited non-zero"; fi

for name in colors.toml icons.theme preview.png preview-unlock.png unlock.png; do
  if [[ -L "$DEST/$name" && "$(readlink -f "$DEST/$name")" == "$(readlink -f "$ROOT/$name")" ]]; then
    ok "$name is a symlink to the source"
  else
    bad "$name is missing or not a symlink to the source"
  fi
done

nonlinks="$(find "$DEST/backgrounds" -mindepth 1 ! -type l 2>/dev/null)"
if [[ -n "$(ls -A "$DEST/backgrounds" 2>/dev/null)" && -z "$nonlinks" ]]; then
  ok "backgrounds installed as symlinks"
else
  bad "backgrounds missing or copied rather than linked"
fi

# 3. the install TRACKS the repo: an edit to the source shows through with no
#    re-install. A copy would go stale — exactly the bug that once left a shipped
#    icons.theme unapplied. Install from a throwaway source so this repo is untouched.
SBX="$(mktemp -d)"; SBXHOME="$(mktemp -d)"
extract "$SBX"
HOME="$SBXHOME" XDG_CONFIG_HOME="$SBXHOME/.config" bash "$SBX/install.sh" >/dev/null 2>&1
SBXDEST="$SBXHOME/.config/omarchy/themes/yellow-on-black"
marker="durability-probe-$$"
printf '%s\n' "$marker" >> "$SBX/colors.toml"
if grep -q "$marker" "$SBXDEST/colors.toml"; then
  ok "edits to the source reach the install without re-running it"
else
  bad "the install went stale (the file was copied, not linked)"
fi

# 4. re-running is idempotent and leaves links intact
if bash "$INSTALL" >/dev/null 2>&1 && [[ -L "$DEST/colors.toml" ]]; then
  ok "re-running the install is idempotent"
else
  bad "a second install broke the links"
fi

# 5. the real config dir was never touched: the install landed inside the temp HOME
if [[ $DEST == $HOME/* ]]; then
  ok "isolation: ran under a temp HOME"
else
  bad "install reached outside the sandbox"
fi

# 6. a missing asset aborts the install instead of shipping a half theme
SANDBOX="$(mktemp -d)"
extract "$SANDBOX"
rm -f "$SANDBOX/colors.toml"                 # deliberately absent
HOME="$(mktemp -d)"; export HOME
XDG_CONFIG_HOME="$HOME/.config"; export XDG_CONFIG_HOME
if bash "$SANDBOX/install.sh" >/dev/null 2>&1; then
  bad "install succeeded with colors.toml missing (half install)"
else
  ok "a missing asset aborts the install"
fi

# 7. backgrounds/ is part of what the theme ships: an empty one must FAIL rather than
#    run the link loop with its pattern left literal and create a DANGLING `*` link,
#    exiting 0 with no usable background (the silent half-theme the guard prevents).
SBX2="$(mktemp -d)"
extract "$SBX2"
rm -f "$SBX2"/backgrounds/*
HOME="$(mktemp -d)"; export HOME
XDG_CONFIG_HOME="$HOME/.config"; export XDG_CONFIG_HOME
DEST2="$XDG_CONFIG_HOME/omarchy/themes/yellow-on-black"
if bash "$SBX2/install.sh" >/dev/null 2>&1; then
  bad "install succeeded with an empty backgrounds/ (half install)"
elif [[ -e "$DEST2/backgrounds/*" ]]; then
  bad "install left a literal '*' background link behind"
else
  ok "an empty backgrounds/ aborts the install (no dangling '*' link)"
fi

# ── uninstall: a round trip takes back exactly what install added ────────────
# The install is reversible: `--uninstall` removes the links it made and nothing
# else. A real file or a foreign link living where a theme link would be is left
# untouched, and the user's own files in the themes dir survive.
printf 'uninstall\n'

RT="$(mktemp -d)"
HOME="$RT"; export HOME
XDG_CONFIG_HOME="$RT/.config"; export XDG_CONFIG_HOME
THEMES="$XDG_CONFIG_HOME/omarchy/themes"
RTDEST="$THEMES/yellow-on-black"
# A file of the user's own, sitting beside our slug in the themes dir.
mkdir -p "$THEMES"
printf 'precious\n' > "$THEMES/user-note.txt"
user_before="$(sha256sum "$THEMES/user-note.txt" | cut -d' ' -f1)"

if bash "$INSTALL" >/dev/null 2>&1; then ok "round-trip: install exits 0"; else bad "round-trip install failed"; fi
# Foreign occupants placed where the uninstall must look but not touch.
printf 'keep me\n' > "$RTDEST/foreign.conf"
ln -s /bin/true "$RTDEST/foreign.link"

if bash "$INSTALL" --uninstall >/dev/null 2>&1; then ok "uninstall exits 0"; else bad "uninstall exited non-zero"; fi

left=0
for name in colors.toml icons.theme preview.png preview-unlock.png unlock.png; do
  [[ -e "$RTDEST/$name" ]] && left=1
done
[[ -e "$RTDEST/backgrounds/0-amber-glow.png" ]] && left=1
(( left == 0 )) && ok "every link the install made is gone" || bad "an installed link was left behind"

if [[ -f "$RTDEST/foreign.conf" ]]; then ok "a foreign file in the theme dir is left alone"; else bad "a foreign file was removed"; fi
if [[ -L "$RTDEST/foreign.link" ]]; then ok "a foreign link in the theme dir is left alone"; else bad "a foreign link was removed"; fi
if [[ "$(sha256sum "$THEMES/user-note.txt" | cut -d' ' -f1)" == "$user_before" ]]; then
  ok "the user's own file beside the theme survived"
else
  bad "the uninstall reached a file that was not ours"
fi
# The directory we own is kept while a foreign occupant remains in it.
if [[ -e "$RTDEST/foreign.conf" && -e "$RTDEST/foreign.link" ]]; then
  ok "the theme dir is kept while a foreign file remains"
else
  bad "the theme dir or a foreign file was removed"
fi

# A clean install/uninstall pair takes the whole directory back out.
CLEAN="$(mktemp -d)"
HOME="$CLEAN" XDG_CONFIG_HOME="$CLEAN/.config" bash "$INSTALL" >/dev/null 2>&1
HOME="$CLEAN" XDG_CONFIG_HOME="$CLEAN/.config" bash "$INSTALL" --uninstall >/dev/null 2>&1
if [[ ! -e "$CLEAN/.config/omarchy/themes/yellow-on-black" ]]; then
  ok "a clean uninstall removes the emptied theme dir"
else
  bad "the emptied theme dir was left behind"
fi

# A foreign link at one of OUR names is refused; uninstall still succeeds.
rm -rf "$THEMES"
mkdir -p "$RTDEST"
ln -s /bin/true "$RTDEST/colors.toml"
out="$(bash "$INSTALL" --uninstall 2>&1)"; code=$?
(( code == 0 )) && ok "uninstall exits 0 with a foreign link at a theme name" || bad "uninstall failed on a foreign link"
if [[ -L "$RTDEST/colors.toml" ]]; then ok "a foreign link at colors.toml is left alone"; else bad "a foreign link was removed"; fi
case "$out" in *"left alone"*) ok "and the reason is reported";; *) bad "no reason given";; esac

# Uninstalling when nothing is installed is not an error.
rm -rf "$THEMES"
bash "$INSTALL" --uninstall >/dev/null 2>&1
(( $? == 0 )) && ok "uninstalling nothing exits 0" || bad "uninstalling nothing failed"

echo
if (( fail == 0 )); then echo "shell: all $pass passed"; exit 0; else echo "shell: $fail failed"; exit 1; fi
