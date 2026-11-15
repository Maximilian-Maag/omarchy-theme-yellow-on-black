#!/bin/bash
# Install Yellow On Black as a user Omarchy theme (no root needed).
#
#   ./install.sh              link the theme into the user's Omarchy themes dir
#   ./install.sh --uninstall  remove the links this script made, and only those
#
# The install is a set of SYMLINKS into this working tree, not a copy. Omarchy
# applies a theme from ~/.config/omarchy/themes/<slug>/, so a copy silently goes
# stale the moment this repo changes: a file added here (icons.theme, say) never
# reaches the desktop until install.sh is re-run. Symlinks make `omarchy theme set
# "Yellow On Black"` always stage the current repo — omarchy-theme-set copies the
# staged theme with `cp -r`, which preserves links, so the staged theme reads here.
#
# `--uninstall` removes a link only when it points into this checkout: a real file
# someone put there, or a link pointing somewhere else, is left untouched.
set -euo pipefail

HERE="$(dirname "${BASH_SOURCE[0]}")"
SRC="$(cd "$HERE" && pwd)"
DEST="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/themes/yellow-on-black"

say() { printf '  %s\n' "$1"; }
warn() { printf 'WARNING: %s\n' "$1" >&2; }

# unlink_ours <path> <source it must point at> — remove a symlink only when it
# resolves to the file this checkout ships; a real file, or a link pointing
# elsewhere, is left alone.
unlink_ours() {
  local dest="$1" source="$2"
  if [[ -L $dest ]] && [[ "$(readlink -f "$dest")" == "$(readlink -f "$source")" ]]; then
    rm -f "$dest"
    say "removed $dest"
  elif [[ -e $dest ]]; then
    warn "$dest is not a link into this checkout — left alone."
  fi
}

uninstall() {
  echo "yellow-on-black: uninstalling from $DEST"
  for name in colors.toml icons.theme preview.png preview-unlock.png unlock.png; do
    unlink_ours "$DEST/$name" "$SRC/$name"
  done
  # Every background we shipped is a link; walk whatever is in the dir and take
  # back only our links, so a background dropped from the repo (still linked on
  # disk from an older install) is removed too.
  if [[ -d $DEST/backgrounds ]]; then
    shopt -s nullglob
    for link in "$DEST"/backgrounds/*; do
      unlink_ours "$link" "$SRC/backgrounds/$(basename "$link")"
    done
  fi
  # Take the directory back out only when it is empty — anything we did not
  # install keeps it in place. rmdir is allowed to fail (a foreign file keeps the
  # directory) without taking the uninstall down with it; written as `if ! …` so
  # there is no `|| true` an `&&` mutant could sit behind, indistinguishable.
  if ! rmdir "$DEST/backgrounds" 2>/dev/null; then :; fi
  if ! rmdir "$DEST" 2>/dev/null; then :; fi
  echo "Done."
}

if [[ ${1:-} == --uninstall ]]; then
  uninstall
  exit 0
fi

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
