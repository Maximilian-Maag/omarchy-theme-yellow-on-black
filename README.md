# Yellow On Black

A black-and-gold theme for [Omarchy](https://omarchy.org/): pure-black background,
gold text, amber accents. Monochrome-amber in spirit, but the ANSI colours keep just
enough hue separation that a terminal stays readable.

Because Omarchy regenerates every themed app from `colors.toml`, the theme applies
system-wide — Hyprland window borders, the shell/bar, notifications, terminals
(alacritty, foot, ghostty, kitty), btop, chromium, neovim, VS Code, helix — with no
per-app code.

## Palette

| role | colour |
|------|--------|
| background | `#000000` |
| foreground | `#ffd700` |
| accent | `#ffcc00` |
| selection | `#33301a` |
| active border | `rgba(ffcc00ff) rgba(ffaa00ff) 45deg` |
| red / yellow / green / cyan / blue / magenta | amber–gold ramp |

## Requirements

- Omarchy (any version that applies a theme from `~/.config/omarchy/themes/`).
- No root: the install is a set of symlinks in your own config.

## Install

```bash
git clone https://github.com/Maximilian-Maag/omarchy-theme-yellow-on-black.git
cd omarchy-theme-yellow-on-black
make install            # symlinks the theme into ~/.config/omarchy/themes/yellow-on-black/
omarchy theme set "Yellow On Black"
```

`make install` (or `./install.sh`) links the theme files into
`~/.config/omarchy/themes/yellow-on-black/` rather than copying them. Omarchy
applies a theme from that directory, so a *copy* goes stale the moment this repo
changes — a file added here would not reach the desktop until the install was
re-run. That is exactly how a shipped `icons.theme` once failed to apply: the
installed copy predated it, so `omarchy-theme-set-gnome` fell back to `Yaru-blue`.
The symlinks mean `omarchy theme set` always stages the current repo;
`omarchy-theme-set` copies the staged theme with `cp -r`, which preserves the
links, so the staged theme reads straight from your clone.

The theme is a *user* theme (written by hand, not cloned by `omarchy theme install`),
so its `colors.toml`, background and lock-screen art are all kept as-is.

## Contents

```
colors.toml                 # the palette every templated app is rendered from
icons.theme                 # Yaru-yellow — the GNOME icon theme omarchy-theme-set-gnome reads
backgrounds/0-amber-glow.png
preview.png                 # theme-switcher thumbnail
unlock.png                  # lock screen
tests/                      # unit, regression and shell checks for the palette + installer
tools/                      # policy-as-code, test runner and mutation runner
```

## Notes

- Switching is `omarchy theme set "<name>"` (or the switcher); it is reversible.
- `icons.theme` names `Yaru-yellow`, matching the theme accent, so the GNOME icon theme follows
  the theme (every stock Omarchy theme ships one; without it `omarchy-theme-set-gnome` falls back
  to `Yaru-blue`).
- Thunderbird's chrome is themed by the separate `omarchy-thunderbird` plugin; a
  theme the plugin's renderer does not know will fall back to its base colours until
  that renderer is made palette-agnostic.

## Testing

A theme is data, so the harness pins the data contract rather than mutating code.

```bash
make test      # policy -> unit -> regression -> shell -> mutation
make check     # the same without the mutation pass
```

- **unit** — every colour slot a stock theme declares is present, every value is a
  well-formed colour, the background really is black, and the palette meets WCAG
  AA/AAA contrast ratios on it.
- **regression** — slot parity (no slot silently dropped), the Hyprland active-border
  style, and that the installer links every shipped asset.
- **shell** + **mutation** — `install.sh` links the theme into a throwaway
  `XDG_CONFIG_HOME`, an edit to the source shows through the install with no
  re-install (the staleness this repo exists to avoid), it refuses a half-install
  when an asset is missing, and it is the single mutation target (the only code a
  theme ships).

## Uninstall

```bash
omarchy theme set "<another theme>"    # move off it first
bash install.sh --uninstall
```

Removes only the symlinks that point into this checkout. A real file at any of those
paths is left alone, so a theme you wrote yourself under the same name survives.

## Licence

MIT.
