from __future__ import annotations

import argparse
from pathlib import Path

from song_tools import SongValidationError, build_dataset, load_songs_directory, write_dataset_json


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--songs-dir", default="songs")
    parser.add_argument("--output", default="generated/songs.public.json")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    songs_dir = Path(args.songs_dir)
    output_path = Path(args.output)

    try:
        songs, warnings = load_songs_directory(songs_dir)
    except SongValidationError as exc:
        for error in exc.errors:
            print(f"ERROR: {error}")
        return 1

    dataset = build_dataset(songs)
    write_dataset_json(output_path, dataset)

    print(f"Wrote {len(songs)} songs to {output_path}.")
    if warnings:
        print("Warnings:")
        for warning in warnings:
            print(f"- {warning}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
