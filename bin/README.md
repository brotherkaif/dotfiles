# bin

Cross-platform personal scripts that belong in `~/.local/bin/` on every machine.

This package is part of the **universal** stow set, so it is stowed on macOS and
Linux/Omarchy alike.

Put scripts here as `bin/.local/bin/<name>` so stow maps them onto
`~/.local/bin/<name>`. Keep the executable bit set (`chmod +x`) so they are
runnable after stowing.

Only user-owned, non-secret scripts belong here. Never commit anything
machine-identifying or secret (tokens, keys, `.netrc`).

Scripts that are Linux/Omarchy-specific should go in the `omarchy-local`
package instead.

## Contents

| Script | Purpose |
|--------|---------|
| `dj-playlists.py` | Generate/validate DJ `.m3u8` playlists against `~/Music/LIBRARY` (used by `proton-dj-sync.sh`) |
| `music-library-prep` | Batch-tag, rename and organise downloaded tracks into `LIBRARY/` and `DJ/` folders (needs `kid3-cli`) |
| `prepare-playlist.py` | Reads a Rekordbox playlist export (UTF-16 tab-separated) and interactively collects start timecodes, producing a Markdown tracklist |
| `prepare-playlist.sh` | Wrapper intended to run the Python helper via `python3`. **Known bug:** it calls `prepare_playlist.py` (underscore) but the file is `prepare-playlist.py` (hyphen), so the wrapper fails; run the `.py` directly until fixed |
| `sync-music-library` | `proton-drive` download of the remote `Music/LIBRARY` into `~/Music` |
| `sync-music-dj` | `proton-drive` download of the remote `Music/DJ` into `~/Music` |
| `vibe` | Prints an ASCII-art "vibe": `vibe hypervisor` prints `vibes/hypervisor.txt`; with no argument it lists the available vibes |
| `vibes/` | The ASCII-art `*.txt` files used by `vibe` |

The music scripts need `proton-drive` and/or `kid3-cli` installed, so in
practice they are only useful on machines with that tooling (Omarchy).
