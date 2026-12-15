# omarchy-local

This package is the home for *personal* scripts/binaries that belong in
`~/.local/bin/` on Omarchy (Linux/Wayland) machines only. It is part of the
**linux-desktop** stow set.

Put scripts here as `omarchy-local/.local/bin/<name>` so stow maps them onto
`~/.local/bin/<name>`.

Currently tracked:

- `proton-dj-sync.sh` — one-way mirror of Proton Drive `Music/LIBRARY` into
  `~/Music/LIBRARY` plus `PLAYLISTS` sync, run by the `systemd` package's
  `proton-dj-sync.timer` every 6 hours (needs `proton-drive`; logs to
  `~/.local/state/proton-dj/sync.log`).

Scripts that need to be available on macOS too should go in the `bin` package
instead, which is part of the universal stow set.

Only user-owned, non-secret scripts belong here. Never commit anything
machine-identifying or secret (tokens, keys, `.netrc`).
