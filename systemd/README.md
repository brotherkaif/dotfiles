# systemd

User systemd units stowed into `~/.config/systemd/user/` on `linux-desktop` (Omarchy) machines.

Units here are stowed with `--no-folding` so `~/.config/systemd/user/` stays a real directory and machine-local `*.target.wants/` symlinks or Omarchy-managed units remain outside this repo.

After stowing (handled automatically by `bootstrap.sh` on `linux-desktop`), enable the Proton DJ sync timer with:

```sh
systemctl --user daemon-reload
systemctl --user enable --now proton-dj-sync.timer
```
