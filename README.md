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
| `bin`            | `.local/bin/`               | universal      | cross-platform personal scripts (see `bin/README.md`) |
| `nvim`           | `.config/nvim/`             | universal      | MiniMax (mini.nvim) |
| `tmux`           | `.config/tmux/tmux.conf`    | universal      | prefix `C-Space` (and `C-b`), cross-OS clipboard |
| `git`            | `.config/git/config`, `.gitconfig`, `.gitignore_global` | universal | real config is the XDG file; `~/.gitconfig` is an include shim |
| `starship`       | `.config/starship.toml`     | universal      | minimal prompt |
| `alacritty`      | `.config/alacritty/`        | universal      | see Omarchy notes |
| `opencode`       | `.config/opencode/`         | universal      | opencode config, TUI config (`tui.json`), herdr integration plugins, skills |
| `hypr`           | `.config/hypr/`             | linux-desktop  | Omarchy only; Lua config layered over Omarchy defaults |
| `waybar`         | `.config/waybar/`           | linux-desktop  | placeholder, not yet configured (README only) |
| `walker`         | `.config/walker/`           | linux-desktop  | placeholder, not yet configured (README only) |
| `uwsm`           | `.config/uwsm/`             | linux-desktop  | placeholder, not yet configured (README only) |
| `omarchy-local`  | `.local/bin/`               | linux-desktop  | personal Linux-only scripts (`proton-dj-sync.sh`) |
| `omarchy`        | `.config/omarchy/branding/` | linux-desktop  | screensaver/about branding |
| `herdr`          | `.config/herdr/config.toml` | linux-desktop  | Omarchy herdr config (tmux-style keys); macOS has its own copy, see Omarchy-specific notes |
| `systemd`        | `.config/systemd/user/`     | linux-desktop  | user units (`proton-dj-sync.{service,timer}`) |
| `macos`          | `$HOME` (darwin-specific)   | macos          | shell env + `.config/herdr/config.toml` (macOS-adapted herdr keys) |
| `brew`           | `.config/brew/Brewfile`     | macos          | Homebrew bundle (macOS packages) |

## Per-OS stow sets

- **universal** (all OSes): `bin nvim tmux git starship alacritty opencode`
- **linux-desktop** (Omarchy, or Linux with Hyprland): `hypr waybar walker uwsm omarchy-local omarchy herdr systemd`
- **macos**: `macos brew`

Detection: Darwin → macos; `grep -qi omarchy /etc/os-release` or Linux with
`Hyprland` on PATH → linux-desktop. Any other Linux gets only the universal set.
(`install.sh` separately recognises Omarchy and plain Arch, and only uses it to
install `git` + `stow`.)

Packages stowed with `--no-folding` (so runtime/machine-local files in the
target directory never end up in the repo): `systemd`, `herdr`, `macos`.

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
4. Offers to back up and remove stale Neovim plugin-manager state (LazyVim's
   `lazy/`, Mason's `mason/`, a stray `site/pack/deps`) left in
   `~/.local/share/nvim/` that would break the MiniMax config. It always asks
   first and moves the dirs to `~/.dotfiles-nvim-backup-<timestamp>/`.
5. On linux-desktop, if the `proton-dj-sync` timer was stowed, creates the
   Music/state directories and enables the timer (see "systemd & Proton DJ
   sync" below).
6. Is idempotent — safe to re-run.

## Required manual packages (per OS)

Nothing is installed automatically. Install these yourself:

- **All OSes**: `stow`, `neovim` (0.12+, MiniMax uses the built-in
  `vim.pack`), `tmux`, `git`, `starship`, `alacritty`, `herdr`, `opencode`, a
  Nerd Font (configs reference `JetBrainsMono Nerd Font`; install it on macOS
  via `brew install --cask font-jetbrains-mono-nerd-font`).
- **Omarchy/Arch**: stow via `pacman -S stow`. Everything else (hypr, waybar,
  walker, uwsm, Hyprland, wl-clipboard) is already present on Omarchy. Install
  `wl-clipboard` if missing (tmux clipboard uses `wl-copy`/`wl-paste`, with
  `xclip` as fallback).
- **macOS**: stow via `brew install stow`. tmux clipboard uses `pbcopy`/
  `pbpaste` automatically (no extra install). Install the rest of the macOS
  set with `brew bundle --file=~/.config/brew/Brewfile` (stowed from this
  repo's `brew` package). The Brewfile covers stow, git, neovim, tmux,
  starship, the Nerd Font, ripgrep, fd, lazygit, fzf, herdr and opencode. It
  does **not** install `alacritty`; add it yourself if you want it on macOS.
- **Music tooling (Omarchy only, optional)**: `proton-drive` (sync scripts),
  `kid3-cli` (`music-library-prep`).

## Daily workflow

Because each tracked file is a symlink into this repo, editing a config edits
the repo file directly:

```sh
# edit ~/.config/nvim/...  (it IS dotfiles/nvim/.config/nvim/...)
git -C ~/dotfiles status       # review what changed
git -C ~/dotfiles add <files>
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
- Local-only tool state such as `.crush/` (self-ignored) and `*.db` / `*.log`
  files (see `.gitignore`).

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
- **`opencode`** `plugins/herdr-agent-state.js` and `herdr-tui-session.js`
  are generated by herdr's opencode integration ("managed by herdr"; a
  reinstall overwrites them) — put custom plugins beside them rather than
  editing them. `tui.json` (Omarchy's native TUI config) sets the `system` theme, so it
  follows Omarchy theme switches, and loads the herdr TUI plugin. Keep a single
  `tui.json`: if herdr's integration reinstall creates a `tui.jsonc`, merge its
  `plugin` entry into `tui.json` and delete the `.jsonc`.
  `skills/` holds user skills (currently `rename-payslips`).
- **`hypr`** is a Lua config (`hyprland.lua` loads Omarchy's defaults, then
  `monitors`, `input`, `bindings`, `looknfeel`, `autostart`). Omarchy
  writes `*.lua.bak.<timestamp>` backups next to edited files; `.gitignore`
  excludes them (`*.bak` and `*.bak.*`).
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
