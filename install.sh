#!/bin/bash
# Install Yellow On Black as a user Omarchy theme (no root needed).
#
# The install is a set of SYMLINKS into this working tree, not a copy. Omarchy
# applies a theme from ~/.config/omarchy/themes/<slug>/, so a copy silently goes
# stale the moment this repo changes: a file added here (icons.theme, say) never
# reaches the desktop until install.sh is re-run. Symlinks make `omarchy theme set
# "Yellow On Black"` always stage the current repo — omarchy-theme-set copies the
# staged theme with `cp -r`, which preserves links, so the staged theme reads here.
set -euo pipefail

HERE="$(dirname "${BASH_SOURCE[0]}")"
SRC="$(cd "$HERE" && pwd)"
DEST="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/themes/yellow-on-black"

# Refuse to half-install. A file this theme ships but cannot link renders the
# boot fallback for whatever is missing — far harder to notice than a failure.
for name in colors.toml icons.theme preview.png preview-unlock.png unlock.png; do
  if [[ ! -f "$SRC/$name" ]]; then
    echo "yellow-on-black: missing $name in $SRC" >&2
    exit 1
  fi
done

# backgrounds/ is the rest of what this theme ships, so an empty (or missing) one
# must abort here rather than fall through to the link loop below. Without nullglob
# that loop's pattern stays literal, `ln -s` then creates a DANGLING symlink named
# `*`, and `set -e` never fires — the install would exit 0 with no usable background,
# the exact silent half-theme this guard exists to prevent.
shopt -s nullglob
backgrounds=("$SRC"/backgrounds/*)
if (( ${#backgrounds[@]} == 0 )); then
  echo "yellow-on-black: no backgrounds in $SRC/backgrounds" >&2
  exit 1
fi

# Rebuild the managed directory so a file dropped from the repo cannot linger.
rm -rf "$DEST"
mkdir -p "$DEST/backgrounds"

for name in colors.toml icons.theme preview.png preview-unlock.png unlock.png; do
  ln -s "$SRC/$name" "$DEST/$name"
done
for background in "${backgrounds[@]}"; do
  ln -s "$background" "$DEST/backgrounds/$(basename "$background")"
done

echo "Installed to $DEST (symlinked to $SRC)"
echo "Apply with:  omarchy theme set \"Yellow On Black\""
