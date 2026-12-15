# dotfiles

Cross-platform dotfiles managed with [GNU Stow](https://www.gnu.org/software/stow/).
One repo, one layout, bootstrapped identically on all machines (2× Omarchy /
Arch + Hyprland, 2× macOS). Linux/Wayland-only packages are only ever stowed on
the Omarchy hosts.

- No templates, no secret managers, no nix/home-manager. Plain symlinks, plain
  stow, plain git.
- Tracked configs are user-owned only. Anything Omarchy-owned, machine-specific,
  or secret lives outside this repo (see "Never track" below).

## Layout

Package-per-tool. The repo root is the stow directory; each package mirrors a
`$HOME`-relative path. Stow with `stow -d ~/dotfiles -t ~ <package>`.

| Package          | Maps onto                   | Set            | Notes |
|------------------|-----------------------------|----------------|-------|
| `bin`            | `.local/bin/`               | universal      | cross-platform personal scripts |
| `nvim`           | `.config/nvim/`             | universal      | MiniMax (mini.nvim) |
| `tmux`           | `.config/tmux/tmux.conf`    | universal      | cross-OS clipboard |
| `git`            | `.config/git/config`, `.gitconfig`, `.gitignore_global` | universal | |
| `starship`       | `.config/starship.toml`     | universal      | |
| `alacritty`      | `.config/alacritty/`        | universal      | see Omarchy notes |
| `opencode`       | `.config/opencode/`         | universal      | opencode config, plugins, skills |
| `hypr`           | `.config/hypr/`             | linux-desktop  | Omarchy only |
| `waybar`         | `.config/waybar/`           | linux-desktop  | not yet configured |
| `walker`         | `.config/walker/`           | linux-desktop  | not yet configured |
| `uwsm`           | `.config/uwsm/`             | linux-desktop  | not yet configured |
| `omarchy-local`  | `.local/bin/`               | linux-desktop  | personal Linux-only scripts (`proton-dj-sync.sh`) |
| `omarchy`        | `.config/omarchy/branding/` | linux-desktop  | screensaver/about branding |
| `cliamp`         | `.config/cliamp/playlists/` | linux-desktop  | local music playlists (LIBRARY / DJ) |
| `herdr`          | `.config/herdr/config.toml` | linux-desktop  | Omarchy herdr config (tmux-style keys); macOS has its own copy, see Omarchy-specific notes |
| `systemd`        | `.config/systemd/user/`     | linux-desktop  | user units (`proton-dj-sync.{service,timer}`) |
| `macos`          | `$HOME` (darwin-specific)   | macos          | shell env + `.config/herdr/config.toml` (macOS-adapted herdr keys) |
| `brew`           | `.config/brew/Brewfile`     | macos          | Homebrew bundle (macOS packages) |

## Per-OS stow sets

- **universal** (all OSes): `bin nvim tmux git starship alacritty opencode`
- **linux-desktop** (Omarchy, or Linux with Hyprland): `hypr waybar walker uwsm omarchy-local omarchy cliamp systemd`
- **macos**: `macos brew`

Detection: Darwin → macos; `grep -qi omarchy /etc/os-release` or Linux with
`Hyprland` on PATH → linux-desktop.

## Quick start (new machine)

On a fresh macOS or Omarchy machine, run the remote one-liner — it installs the
minimum dependencies (git + stow, and Homebrew on macOS if you agree), clones
this repo, and hands off to the stow bootstrap:

```sh
bash <(curl -fsSL https://raw.githubusercontent.com/brotherkaif/dotfiles/main/install.sh)
```

Do **not** pipe to `bash` (`curl ... | bash`) — the interactive prompts need
stdin on the terminal. The script is idempotent (safe to re-run) and asks
before anything significant: Homebrew install, HTTPS vs SSH clone, and whether
to run the stow bootstrap. It only automates `git` + `stow`; all app packages
(nvim, tmux, starship, …) stay manual — see "Required manual packages".

> Security: this runs code fetched over HTTPS from this repo. Review it first
> if unsure: `curl -fsSL <url above> | less`

## Bootstrap

```sh
./bootstrap.sh                  # dry-runs with `stow -n` first; prompts on conflicts
./bootstrap.sh --adopt          # auto-adopt conflicting files into the repo
./bootstrap.sh --prefer-repo    # replace stock files with repo versions (backup first)
```

The script:

1. Checks stow is installed — if not, prints the one-line install command for
   the detected OS (`brew install stow` / `pacman -S stow`) and exits. It never
   installs anything.
2. Selects the package set for the detected OS.
3. Runs `stow -n` (dry run) first. If the machine already has files where a
   package wants symlinks (fresh Omarchy installs ship defaults), nothing is
   modified until you decide how to resolve the conflict:
   - **default / `--adopt`**: offers `stow --adopt` per package — the existing
     file is moved *into the repo* and replaced with a symlink. Review and
     commit the adopted file. Use this when the machine's config is something
     you want to keep as the new repo content.
   - **`--prefer-repo`**: the repo is the source of truth. Blocking files are
     backed up to `~/.dotfiles-backup-<timestamp>/` (relative paths preserved)
     and the repo version is symlinked. Use this on fresh installs where the
     machine only has stock defaults — adopting those would clobber repo edits
     (e.g. tmux clipboard / git `excludesfile`). `install.sh` hands off with
     this flag.
4. Is idempotent — safe to re-run.

## Required manual packages (per OS)

Nothing is installed automatically. Install these yourself:

- **All OSes**: `stow`, `neovim`, `tmux`, `git`, `starship`, `alacritty`, a
  Nerd Font (configs reference `JetBrainsMono Nerd Font`; install it on macOS
  via `brew install --cask font-jetbrains-mono-nerd-font`).
- **Omarchy/Arch**: stow via `pacman -S stow`. Everything else (hypr, waybar,
  walker, uwsm, Hyprland, wl-clipboard) is already present on Omarchy. Install
  `wl-clipboard` if missing (tmux clipboard uses `wl-copy`/`wl-paste`, with
  `xclip` as fallback).
- **macOS**: stow via `brew install stow`. tmux clipboard uses `pbcopy`/
  `pbpaste` automatically (no extra install). Install the rest of the macOS
  set with `brew bundle --file=~/.config/brew/Brewfile` (stowed from this
  repo's `brew` package).

## Daily workflow

Because each tracked file is a symlink into this repo, editing a config edits
the repo file directly:

```sh
# edit ~/.config/nvim/...  (it IS dotfiles/nvim/.config/nvim/...)
git -C ~/dotfiles add -A
git -C ~/dotfiles commit -m "nvim: ..."
git -C ~/dotfiles push
# on another machine:  git -C ~/dotfiles pull
```

## Never track (deliberately ignored / excluded)

- `~/.local/share/omarchy/**` — owned by Omarchy itself.
- Anything with secrets, tokens, or machine-identifying data: ssh keys,
  `.netrc`, browser profiles, `.env`, tokens. See `.gitignore` and
  `git/.gitignore_global`.
- Caches, plugin-manager state, `node_modules`, `~/.local/state`, `~/.cache`.

## Omarchy-specific notes

- **`alacritty`** imports the Omarchy theme from
  `~/.local/state/omarchy/current/theme/alacritty.toml` (kept as-is). That path
  only exists on Omarchy — on macOS, remove/adjust that `general.import` line
  or alacritty will fail to start.
- **`nvim`** is MiniMax-based (see `nvim/.config/nvim/README.md`) and does not
  track any Omarchy theme state. On Omarchy, `plugin/45_omarchy.lua` parses
  `~/.local/state/omarchy/current/theme/neovim.lua` (generated and managed by
  Omarchy's theme system), applies the colorscheme it describes, and
  hot-reloads it in place. Without it (macOS), no theme plugins are installed
  and MiniMax uses Neovim's default colorscheme.
  `plugin/42_remote_clipboard.lua` reads `/proc` for remote-session detection;
  the reads are `pcall`-wrapped so it degrades gracefully on macOS.
- **`herdr`** mirrors the tmux config (session → workspace, window → tab,
  pane → pane). Omarchy's `herdr/.config/herdr/config.toml` also binds direct
  `alt+…` / `ctrl+alt+…` chords, which herdr only decodes via the kitty keyboard
  protocol. macOS Terminal.app doesn't speak it, so macOS uses
  `macos/.config/herdr/config.toml`: every `prefix+<key>` binding is identical,
  the direct chords are dropped, and direct-only actions (pane focus, move tab)
  get prefix equivalents (`prefix+arrows`, `prefix+shift+h/l`, `prefix+ctrl+r`
  for resize mode). Keep the `prefix+` bindings in sync between the two files.
  Both packages are stowed with `--no-folding` so herdr's sockets/logs in
  `~/.config/herdr/` never end up in the repo. Validate with `herdr config check`.
- **`tmux`** `?` keybinding opens `omarchy-menu-tmux-keybindings`, which only
  exists on Omarchy. Clipboard itself is cross-OS (see "Required packages").
- **`omarchy`** tracks the user-owned `~/.config/omarchy/branding/` (screensaver
  and about ASCII art). Edit via `omarchy branding screensaver text` or directly
  on the symlink; it survives `omarchy update` because it lives in `~/.config/`,
  not `/usr/share/omarchy/`. The scratch `hypervisor*.txt` files are tracked too,
  matching the machine's current state.
- **`systemd` & Proton DJ sync**: `dj-playlists.py` (`bin`), `proton-dj-sync.sh`
  (`omarchy-local`), and `proton-dj-sync.{service,timer}` (`systemd`) work
  together to mirror Proton Drive `LIBRARY` → `~/Music/LIBRARY` and sync
  `PLAYLISTS` every 6 hours. `bootstrap.sh` stows `systemd` with `--no-folding`,
  creates `~/Music/{LIBRARY,PLAYLISTS}` and `~/.local/state/proton-dj`, and runs
  `systemctl --user daemon-reload && systemctl --user enable --now proton-dj-sync.timer`.
  On a fresh Omarchy install, install `proton-drive` and run
  `proton-drive auth login` before/after running `./bootstrap.sh --prefer-repo`.

## History

The previous Nix-based config was declared obsolete and is preserved — not
ported — under the `nix-archive` tag. `main` starts from an empty initial
commit. Nothing from the Nix config was carried over.
