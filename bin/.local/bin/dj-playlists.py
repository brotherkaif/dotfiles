#!/usr/bin/env python3
"""Manage and validate DJ .m3u8 playlists against ~/Music/LIBRARY."""

from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

AUDIO_EXTENSIONS = frozenset({
    ".flac",
    ".mp3",
    ".wav",
    ".aiff",
    ".aif",
    ".m4a",
    ".ogg",
    ".opus",
})

DEFAULT_LIBRARY_DIR = Path.home() / "Music" / "LIBRARY"
DEFAULT_PLAYLISTS_DIR = Path.home() / "Music" / "PLAYLISTS"
ALL_TRACKS_FILENAME = "ALL_TRACKS.m3u8"


def generate_all(library_dir: Path, playlists_dir: Path) -> int:
    """Generate ALL_TRACKS.m3u8 idempotently from flat audio files in LIBRARY."""
    if not library_dir.is_dir():
        print(f"ERROR: Library directory does not exist: {library_dir}", file=sys.stderr)
        return 1

    playlists_dir.mkdir(parents=True, exist_ok=True)

    tracks = sorted(
        entry.name
        for entry in os.scandir(library_dir)
        if entry.is_file() and Path(entry.name).suffix.lower() in AUDIO_EXTENSIONS
    )

    lines = ["#EXTM3U", *(f"../LIBRARY/{name}" for name in tracks)]
    desired_bytes = ("\n".join(lines) + "\n").encode("utf-8")

    target = playlists_dir / ALL_TRACKS_FILENAME
    if target.exists() and target.read_bytes() == desired_bytes:
        print(f"{ALL_TRACKS_FILENAME}: unchanged ({len(tracks)} tracks)")
        return 0

    tmp_path = playlists_dir / f".{ALL_TRACKS_FILENAME}.tmp.{os.getpid()}"
    try:
        tmp_path.write_bytes(desired_bytes)
        os.replace(tmp_path, target)
    finally:
        if tmp_path.exists():
            tmp_path.unlink()

    print(f"{ALL_TRACKS_FILENAME}: updated ({len(tracks)} tracks)")
    return 0


def validate_playlists(
    library_dir: Path,
    playlists_dir: Path,
    strict: bool = False,
) -> int:
    """Recursively validate all .m3u8 playlists against LIBRARY."""
    if not library_dir.is_dir():
        print(f"ERROR: Library directory does not exist: {library_dir}", file=sys.stderr)
        return 1
    if not playlists_dir.is_dir():
        print(f"ERROR: Playlists directory does not exist: {playlists_dir}", file=sys.stderr)
        return 1

    library_resolved = library_dir.resolve()
    playlist_files = sorted(
        p for p in playlists_dir.rglob("*")
        if p.is_file() and p.suffix.lower() == ".m3u8"
    )

    total_tracks = 0
    broken_count = 0

    for playlist_path in playlist_files:
        rel_playlist = playlist_path.relative_to(playlists_dir)
        try:
            content = playlist_path.read_text(encoding="utf-8-sig")
        except UnicodeDecodeError as exc:
            broken_count += 1
            print(f"WARNING: {rel_playlist}: unreadable UTF-8 ({exc})", file=sys.stderr)
            continue

        for line_no, raw in enumerate(content.splitlines(), start=1):
            entry = raw.strip()
            if not entry or entry.startswith("#"):
                continue

            total_tracks += 1

            if "://" in entry or Path(entry).is_absolute():
                broken_count += 1
                print(
                    f"WARNING: {rel_playlist}:{line_no}: non-relative track path: {entry}",
                    file=sys.stderr,
                )
                continue

            resolved = (playlist_path.parent / entry).resolve()
            if not resolved.is_relative_to(library_resolved):
                broken_count += 1
                print(
                    f"WARNING: {rel_playlist}:{line_no}: path escapes LIBRARY: {entry} -> {resolved}",
                    file=sys.stderr,
                )
                continue

            if not resolved.is_file():
                broken_count += 1
                print(
                    f"WARNING: {rel_playlist}:{line_no}: missing target file: {entry}",
                    file=sys.stderr,
                )

    print(
        f"Summary: {len(playlist_files)} playlist(s), "
        f"{total_tracks} track(s), {broken_count} broken reference(s)"
    )
    if strict and broken_count > 0:
        return 1
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Generate ALL_TRACKS.m3u8 and validate recursive .m3u8 playlists."
    )
    parser.add_argument(
        "--library-dir",
        type=Path,
        default=DEFAULT_LIBRARY_DIR,
        help=f"Path to flat music library (default: {DEFAULT_LIBRARY_DIR})",
    )
    parser.add_argument(
        "--playlists-dir",
        type=Path,
        default=DEFAULT_PLAYLISTS_DIR,
        help=f"Path to playlists root (default: {DEFAULT_PLAYLISTS_DIR})",
    )

    subparsers = parser.add_subparsers(dest="command", required=True)
    subparsers.add_parser("generate-all", help="Generate ALL_TRACKS.m3u8 idempotently")

    validate_parser = subparsers.add_parser(
        "validate", help="Recursively validate all .m3u8 playlists"
    )
    validate_parser.add_argument(
        "--strict",
        action="store_true",
        help="Exit with status 1 if any broken references are found",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.command == "generate-all":
        return generate_all(args.library_dir, args.playlists_dir)
    if args.command == "validate":
        return validate_playlists(args.library_dir, args.playlists_dir, strict=args.strict)

    parser.print_help()
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
