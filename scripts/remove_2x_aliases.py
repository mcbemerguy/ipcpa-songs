from __future__ import annotations

import argparse
import re
from pathlib import Path

from song_tools import SongValidationError, iter_song_files, parse_song_markdown, render_song_markdown

REPEATED_ALIAS_RE = re.compile(r"\(2x\)", re.IGNORECASE)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--songs-dir", default="songs")
    parser.add_argument(
        "--write",
        action="store_true",
        help="Apply changes in place. Without this flag the script only reports matches.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    songs_dir = Path(args.songs_dir)

    try:
        song_files = iter_song_files(songs_dir)
    except OSError as exc:
        print(f"ERROR: {exc}")
        return 1

    matched_files = 0
    removed_aliases = 0

    for path in song_files:
        try:
            song, _warnings = parse_song_markdown(path)
        except SongValidationError as exc:
            for error in exc.errors:
                print(f"ERROR: {error}")
            return 1

        aliases_to_remove = [alias for alias in song.aliases if REPEATED_ALIAS_RE.search(alias)]
        if not aliases_to_remove:
            continue

        matched_files += 1
        removed_aliases += len(aliases_to_remove)
        kept_aliases = [alias for alias in song.aliases if not REPEATED_ALIAS_RE.search(alias)]

        print(f"{path}: removing {len(aliases_to_remove)} alias(es)")
        for alias in aliases_to_remove:
            print(f"- {alias}")

        if args.write:
            song.aliases = kept_aliases
            path.write_text(render_song_markdown(song), encoding="utf-8")

    if matched_files == 0:
        print("No aliases containing '(2x)' were found.")
        return 0

    action = "Updated" if args.write else "Found"
    print(f"{action} {matched_files} song file(s) and {removed_aliases} alias(es).")
    if not args.write:
        print("Run again with --write to apply the changes.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
