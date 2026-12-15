# systemd

User systemd units stowed into `~/.config/systemd/user/` on `linux-desktop` (Omarchy) machines.

Units here are stowed with `--no-folding` so `~/.config/systemd/user/` stays a real directory and machine-local `*.target.wants/` symlinks or Omarchy-managed units remain outside this repo.

Tracked units:

- `proton-dj-sync.service` — oneshot that runs `~/.local/bin/proton-dj-sync.sh` (from the `omarchy-local` package).
- `proton-dj-sync.timer` — fires 5 minutes after boot, then every 6 hours.

After stowing (handled automatically by `bootstrap.sh` on `linux-desktop`), enable the Proton DJ sync timer with:

```sh
systemctl --user daemon-reload
systemctl --user enable --now proton-dj-sync.timer
```
