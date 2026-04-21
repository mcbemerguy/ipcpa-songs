from __future__ import annotations

import argparse
from pathlib import Path

from song_tools import SongValidationError, format_song_filename, parse_all_songs_document, render_song_markdown


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", default="all_songs.md")
    parser.add_argument("--output-dir", default="songs")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    input_path = Path(args.input)
    output_dir = Path(args.output_dir)

    try:
        songs, warnings = parse_all_songs_document(input_path)
    except SongValidationError as exc:
        for error in exc.errors:
            print(f"ERROR: {error}")
        return 1

    output_dir.mkdir(parents=True, exist_ok=True)
    for song in songs:
        song_path = output_dir / format_song_filename(song.number)
        song_path.write_text(render_song_markdown(song), encoding="utf-8")

    print(f"Migrated {len(songs)} songs from {input_path} to {output_dir}.")
    if warnings:
        print("Warnings:")
        for warning in warnings:
            print(f"- {warning}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
