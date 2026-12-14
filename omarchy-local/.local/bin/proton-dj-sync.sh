#!/usr/bin/env bash
set -euo pipefail

MUSIC_DIR="${HOME}/Music"
LIBRARY_DIR="${MUSIC_DIR}/LIBRARY"
PLAYLISTS_DIR="${MUSIC_DIR}/PLAYLISTS"
STATE_DIR="${HOME}/.local/state/proton-dj"
LOCK_FILE="${STATE_DIR}/sync.lock"
LOG_FILE="${STATE_DIR}/sync.log"
SHA1_CACHE_FILE="${STATE_DIR}/library-sha1-cache.json"
PLAYLIST_TOOL="${HOME}/.local/bin/dj-playlists.py"

REMOTE_BASE="/my-files/03 RESOURCES/Music"
REMOTE_LIBRARY="${REMOTE_BASE}/LIBRARY"
REMOTE_PLAYLISTS="${REMOTE_BASE}/PLAYLISTS"

MAX_LOG_BYTES=5242880
BULK_DOWNLOAD_THRESHOLD=25

export TERM="${TERM:-dumb}"

mkdir -p "$LIBRARY_DIR" "$PLAYLISTS_DIR" "$STATE_DIR"

if [[ -f "$LOG_FILE" ]]; then
  log_size=$(stat -c '%s' "$LOG_FILE" 2>/dev/null || echo 0)
  if (( log_size > MAX_LOG_BYTES )); then
    mv -f "$LOG_FILE" "${LOG_FILE}.1"
  fi
fi

exec > >(tee -a "$LOG_FILE") 2>&1

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$*"
}

TMP_DIR=""
cleanup() {
  if [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  log "Another proton-dj-sync instance is already running; exiting cleanly."
  exit 0
fi

TMP_DIR=$(mktemp -d "${STATE_DIR}/tmp.XXXXXX")

log "Starting Proton DJ sync..."

# 1. Strict one-way mirror of LIBRARY (Proton Drive -> ~/Music/LIBRARY)
log "Fetching remote LIBRARY manifest from ${REMOTE_LIBRARY}..."
MANIFEST_JSON="${TMP_DIR}/library.json"
if ! proton-drive filesystem list "$REMOTE_LIBRARY" --json > "$MANIFEST_JSON"; then
  log "ERROR: Failed to list remote LIBRARY; aborting to preserve local state."
  exit 1
fi

MISSING_NUL="${TMP_DIR}/missing.nul"
log "Reconciling local LIBRARY against remote manifest (pruning drift & checking integrity)..."
python3 - "$MANIFEST_JSON" "$LIBRARY_DIR" "$SHA1_CACHE_FILE" "$MISSING_NUL" <<'PY'
import hashlib
import json
import os
import shutil
import sys
from pathlib import Path

manifest_path = Path(sys.argv[1])
library_dir = Path(sys.argv[2])
cache_path = Path(sys.argv[3])
missing_nul_path = Path(sys.argv[4])

try:
    raw = manifest_path.read_text(encoding="utf-8").strip()
    entries = json.loads(raw)
except Exception as exc:
    print(f"ERROR: Invalid remote LIBRARY JSON: {exc}", file=sys.stderr)
    sys.exit(1)

if not isinstance(entries, list) or len(entries) == 0:
    print("ERROR: Remote LIBRARY manifest is empty or not a list; aborting prune.", file=sys.stderr)
    sys.exit(1)

remote_files: dict[str, tuple[int | None, str | None]] = {}
for idx, item in enumerate(entries):
    if not isinstance(item, dict):
        print(f"ERROR: Unexpected entry at index {idx}; aborting.", file=sys.stderr)
        sys.exit(1)
    name_obj = item.get("name") or {}
    if not name_obj.get("ok") or not name_obj.get("value"):
        print(f"ERROR: Undecrypted or empty node name at index {idx}; aborting prune.", file=sys.stderr)
        sys.exit(1)
    name = name_obj["value"]
    if "/" in name or "\0" in name or name in {".", ".."}:
        print(f"ERROR: Unsafe remote filename {name!r}; aborting.", file=sys.stderr)
        sys.exit(1)
    if item.get("type") != "file":
        print(f"WARNING: Skipping non-file node in flat LIBRARY: {name} (type={item.get('type')})")
        continue

    rev = item.get("activeRevision") or {}
    claimed_size = rev.get("claimedSize")
    digests = rev.get("claimedDigests") or {}
    claimed_sha1 = digests.get("sha1")
    remote_files[name] = (
        int(claimed_size) if claimed_size is not None else None,
        str(claimed_sha1).lower() if claimed_sha1 else None,
    )

if not remote_files:
    print("ERROR: Remote LIBRARY contains zero file entries; aborting prune.", file=sys.stderr)
    sys.exit(1)

sha1_cache: dict[str, list] = {}
if cache_path.is_file():
    try:
        loaded = json.loads(cache_path.read_text(encoding="utf-8"))
        if isinstance(loaded, dict):
            sha1_cache = loaded
    except Exception:
        sha1_cache = {}

def file_sha1(path: Path) -> str:
    h = hashlib.sha1()
    with path.open("rb") as fh:
        while chunk := fh.read(1024 * 1024):
            h.update(chunk)
    return h.hexdigest()

pruned = 0
removed_modified = 0
new_cache: dict[str, list] = {}

for entry in sorted(os.scandir(library_dir), key=lambda e: e.name):
    local_path = Path(entry.path)
    if entry.name not in remote_files:
        if entry.is_dir(follow_symlinks=False):
            shutil.rmtree(local_path)
        else:
            local_path.unlink()
        pruned += 1
        print(f"Pruned local-only drift: {entry.name}")
        continue

    if not entry.is_file(follow_symlinks=False):
        if entry.is_dir(follow_symlinks=False):
            shutil.rmtree(local_path)
        else:
            local_path.unlink()
        removed_modified += 1
        print(f"Removed non-regular local entry for re-download: {entry.name}")
        continue

    remote_size, remote_sha1 = remote_files[entry.name]
    st = local_path.stat()

    if remote_size is not None and st.st_size != remote_size:
        local_path.unlink()
        removed_modified += 1
        print(f"Removed size-mismatched local file ({st.st_size} != {remote_size}): {entry.name}")
        continue

    if remote_sha1:
        cached = sha1_cache.get(entry.name)
        if (
            isinstance(cached, list)
            and len(cached) == 4
            and cached[0] == st.st_size
            and cached[1] == st.st_mtime_ns
            and cached[2] == st.st_ctime_ns
        ):
            local_sha1 = cached[3]
        else:
            local_sha1 = file_sha1(local_path)

        if local_sha1 != remote_sha1:
            local_path.unlink()
            removed_modified += 1
            print(f"Removed modified local file (SHA-1 mismatch): {entry.name}")
            continue

        new_cache[entry.name] = [st.st_size, st.st_mtime_ns, st.st_ctime_ns, local_sha1]

missing = [name for name in sorted(remote_files) if not (library_dir / name).is_file()]

tmp_cache = cache_path.with_name(f".{cache_path.name}.tmp.{os.getpid()}")
tmp_cache.write_text(json.dumps(new_cache), encoding="utf-8")
os.replace(tmp_cache, cache_path)

with missing_nul_path.open("wb") as fh:
    for name in missing:
        fh.write(name.encode("utf-8") + b"\0")

print(
    f"LIBRARY reconcile: remote={len(remote_files)}, pruned={pruned}, "
    f"invalidated={removed_modified}, to_download={len(missing)}"
)
PY

mapfile -d '' -t missing_files < "$MISSING_NUL"
missing_count=${#missing_files[@]}

if (( missing_count == 0 )); then
  log "LIBRARY is up to date; skipping download."
elif (( missing_count <= BULK_DOWNLOAD_THRESHOLD )); then
  log "Downloading ${missing_count} missing/updated LIBRARY file(s)..."
  remote_targets=()
  for name in "${missing_files[@]}"; do
    remote_targets+=("${REMOTE_LIBRARY}/${name}")
  done
  proton-drive filesystem download \
    --file-conflict-strategy remove \
    --folder-conflict-strategy merge \
    "${remote_targets[@]}" \
    "$LIBRARY_DIR"
else
  log "Downloading ${missing_count} missing/updated LIBRARY files (bulk folder sync)..."
  proton-drive filesystem download \
    --file-conflict-strategy skip \
    --folder-conflict-strategy merge \
    "$REMOTE_LIBRARY" \
    "$MUSIC_DIR"
fi

# 2. Recursive download of PLAYLISTS (Proton Drive -> ~/Music/PLAYLISTS)
log "Pulling remote PLAYLISTS updates..."
proton-drive filesystem download \
  --file-conflict-strategy skip \
  --folder-conflict-strategy merge \
  "$REMOTE_PLAYLISTS" \
  "$MUSIC_DIR"

# 3. Generate ALL_TRACKS.m3u8 and validate all playlists recursively
log "Generating ALL_TRACKS.m3u8 and validating playlists..."
"$PLAYLIST_TOOL" --library-dir "$LIBRARY_DIR" --playlists-dir "$PLAYLISTS_DIR" generate-all
"$PLAYLIST_TOOL" --library-dir "$LIBRARY_DIR" --playlists-dir "$PLAYLISTS_DIR" validate

# 4. Recursive upload of PLAYLISTS (~/Music/PLAYLISTS -> Proton Drive)
mapfile -d '' -t playlist_items < <(
  find "$PLAYLISTS_DIR" -mindepth 1 -maxdepth 1 -not -name '.*.tmp.*' -print0 | sort -z
)

if (( ${#playlist_items[@]} > 0 )); then
  log "Uploading PLAYLISTS (${#playlist_items[@]} top-level item(s)) to ${REMOTE_PLAYLISTS}..."
  proton-drive filesystem upload \
    --file-conflict-strategy create-new-revision \
    --folder-conflict-strategy merge \
    --skip-thumbnails \
    "${playlist_items[@]}" \
    "$REMOTE_PLAYLISTS"
else
  log "No local PLAYLISTS items to upload."
fi

log "Proton DJ sync completed successfully."
