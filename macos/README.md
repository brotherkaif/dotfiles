# macos

This package is stowed **only on macOS** machines (never on Omarchy/Linux).
Place anything darwin-specific here, mapped onto `$HOME`, e.g.:

- `macos/.config/...` → `~/.config/...` (macOS-only app configs)
- `macos/.zprofile` → `~/.zprofile` (shell env for Darwin)
- `macos/.zshrc` → `~/.zshrc` (interactive defaults + Starship prompt)

Currently tracked:

- `.zprofile`, `.zshrc`
- `.config/herdr/config.toml` — macOS-adapted herdr keybindings (Terminal.app
  has no kitty keyboard protocol, so no direct `alt+…` chords). Mirror of
  `herdr/.config/herdr/config.toml`, which is the Omarchy version.

This package is stowed with `--no-folding` (see `bootstrap.sh`) so
`~/.config/herdr/` stays a real directory for herdr's runtime state.

Only user-owned, non-secret config belongs here. See the root `README.md` for
the per-OS stow sets and the `bootstrap.sh` OS detection logic.
