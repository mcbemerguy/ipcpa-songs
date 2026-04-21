from __future__ import annotations

import json
import re
import unicodedata
from dataclasses import dataclass
from pathlib import Path
from typing import Any

PADDING_WIDTH = 4
SONG_FILE_RE = re.compile(r"^(\d{%d,})\.md$" % PADDING_WIDTH)
ALL_SONGS_HEADING_RE = re.compile(r"^(?:#\s*)?\*\*(\d+)(?:\\\.|\.)\s*(.*?)\*\*\s*$", re.MULTILINE)
FRONTMATTER_KEY_RE = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*)\s*:\s*(.*)$")
FRONTMATTER_LIST_ITEM_RE = re.compile(r"^\s*-\s+(.*)$")
INDEX_ENTRY_RE = re.compile(r"^(.*?)\s+(\d+)\s*$")
TITLE_TRAILING_PUNCTUATION_RE = re.compile(r"[\s.,;:!?]+$")
MARKDOWN_ESCAPE_RE = re.compile(r"\\([\\`*_{}\[\]()#+\-.!])")


class SongValidationError(Exception):
    def __init__(self, errors: list[str]):
        self.errors = errors
        super().__init__("\n".join(errors))


@dataclass(slots=True)
class Song:
    number: int
    title: str
    aliases: list[str]
    lyrics: str


def format_song_filename(number: int) -> str:
    return f"{number:0{PADDING_WIDTH}d}.md"


def yaml_quote(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def decode_yaml_string(value: str) -> str:
    value = value.strip()
    if len(value) >= 2 and value[0] == value[-1] == "'":
        return value[1:-1].replace("''", "'")
    if len(value) >= 2 and value[0] == value[-1] == '"':
        return value[1:-1].replace('\\"', '"')
    return value


def unescape_markdown(text: str) -> str:
    return MARKDOWN_ESCAPE_RE.sub(r"\1", text)


def normalize_text(text: str) -> str:
    text = text.strip().casefold()
    text = unicodedata.normalize("NFD", text)
    text = "".join(ch for ch in text if unicodedata.category(ch) != "Mn")
    text = re.sub(r"\s+", " ", text)
    return text.strip()


def normalize_titleish(text: str) -> str:
    return TITLE_TRAILING_PUNCTUATION_RE.sub("", normalize_text(text))


def titles_equivalent(left: str, right: str) -> bool:
    return normalize_titleish(left) == normalize_titleish(right)


def split_stanzas(lyrics: str) -> list[str]:
    stanzas: list[str] = []
    current: list[str] = []
    for line in lyrics.splitlines():
        if line.strip():
            current.append(line)
            continue
        if current:
            stanzas.append("\n".join(current))
            current = []
    if current:
        stanzas.append("\n".join(current))
    return stanzas


def canonicalize_lyrics(text: str) -> str:
    cleaned_lines: list[str] = []
    for raw_line in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        stripped_line = raw_line.strip()
        if stripped_line == "#":
            cleaned_lines.append("")
            continue
        cleaned_lines.append(unescape_markdown(raw_line.rstrip()))

    while cleaned_lines and not cleaned_lines[0].strip():
        cleaned_lines.pop(0)
    while cleaned_lines and not cleaned_lines[-1].strip():
        cleaned_lines.pop()

    canonical_lines: list[str] = []
    previous_blank = False
    for line in cleaned_lines:
        is_blank = not line.strip()
        if is_blank:
            if previous_blank:
                continue
            canonical_lines.append("")
        else:
            canonical_lines.append(line)
        previous_blank = is_blank

    return "\n".join(canonical_lines)


def parse_frontmatter(raw: str, path: Path) -> tuple[dict[str, Any], str]:
    lines = raw.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    if not lines or lines[0].strip() != "---":
        raise SongValidationError([f"{path}: expected YAML frontmatter opening '---'"])

    closing_index = None
    for index in range(1, len(lines)):
        if lines[index].strip() == "---":
            closing_index = index
            break
    if closing_index is None:
        raise SongValidationError([f"{path}: expected YAML frontmatter closing '---'"])

    metadata = parse_frontmatter_lines(lines[1:closing_index], path)
    body = "\n".join(lines[closing_index + 1 :])
    return metadata, body


def parse_frontmatter_lines(lines: list[str], path: Path) -> dict[str, Any]:
    metadata: dict[str, Any] = {}
    index = 0
    while index < len(lines):
        line = lines[index]
        if not line.strip():
            index += 1
            continue

        key_match = FRONTMATTER_KEY_RE.match(line)
        if not key_match:
            raise SongValidationError([f"{path}: invalid frontmatter line: {line}"])

        key = key_match.group(1)
        raw_value = key_match.group(2).strip()
        if key in metadata:
            raise SongValidationError([f"{path}: duplicate frontmatter key '{key}'"])

        if key == "aliases":
            if raw_value and raw_value != "[]":
                raise SongValidationError([f"{path}: aliases must be an empty list or block list"])
            aliases: list[str] = []
            index += 1
            while index < len(lines):
                candidate = lines[index]
                if not candidate.strip():
                    index += 1
                    continue
                if FRONTMATTER_KEY_RE.match(candidate):
                    break
                item_match = FRONTMATTER_LIST_ITEM_RE.match(candidate)
                if not item_match:
                    raise SongValidationError([f"{path}: invalid aliases item: {candidate}"])
                aliases.append(decode_yaml_string(item_match.group(1).strip()))
                index += 1
            metadata[key] = aliases
            continue

        metadata[key] = decode_yaml_string(raw_value)
        index += 1

    return metadata


def parse_song_markdown(path: Path) -> tuple[Song, list[str]]:
    metadata, raw_body = parse_frontmatter(path.read_text(encoding="utf-8"), path)

    errors: list[str] = []
    warnings: list[str] = []

    raw_number = metadata.get("number")
    try:
        number = int(str(raw_number))
    except (TypeError, ValueError):
        errors.append(f"{path}: number must be a positive integer")
        number = -1

    raw_title = metadata.get("title")
    title = raw_title.strip() if isinstance(raw_title, str) else ""
    if not title:
        errors.append(f"{path}: title is required")

    raw_aliases = metadata.get("aliases", [])
    aliases: list[str] = []
    if raw_aliases == "":
        raw_aliases = []
    if not isinstance(raw_aliases, list):
        errors.append(f"{path}: aliases must be a list of strings")
    else:
        for alias in raw_aliases:
            if not isinstance(alias, str) or not alias.strip():
                errors.append(f"{path}: aliases must contain only non-empty strings")
                continue
            aliases.append(alias.strip())

    lyrics = canonicalize_lyrics(raw_body)
    if not lyrics.strip():
        errors.append(f"{path}: lyrics body must not be empty")

    expected_name = format_song_filename(number) if number > 0 else None
    if expected_name and path.name != expected_name:
        errors.append(f"{path}: filename must match the song number ({expected_name})")

    if number <= 0:
        errors.append(f"{path}: number must be greater than zero")

    duplicate_aliases = find_duplicate_values(aliases)
    for duplicate in duplicate_aliases:
        errors.append(f"{path}: duplicate alias '{duplicate}'")

    for alias in aliases:
        if title and titles_equivalent(alias, title):
            warnings.append(f"{path}: alias duplicates title: {alias}")

    if has_trailing_whitespace(raw_body):
        warnings.append(f"{path}: trailing whitespace found in lyrics")
    if has_repeated_blank_lines(raw_body):
        warnings.append(f"{path}: repeated blank lines found in lyrics")

    if errors:
        raise SongValidationError(errors)

    return Song(number=number, title=title, aliases=aliases, lyrics=lyrics), warnings


def has_trailing_whitespace(text: str) -> bool:
    for line in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        if line.rstrip() != line:
            return True
    return False


def has_repeated_blank_lines(text: str) -> bool:
    blank_run = 0
    for line in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        if line.strip():
            blank_run = 0
            continue
        blank_run += 1
        if blank_run >= 2:
            return True
    return False


def find_duplicate_values(values: list[str]) -> list[str]:
    duplicates: list[str] = []
    seen: dict[str, str] = {}
    for value in values:
        key = normalize_titleish(value)
        if key in seen:
            duplicates.append(value)
        else:
            seen[key] = value
    return duplicates


def iter_song_files(songs_dir: Path) -> list[Path]:
    paths: list[Path] = []
    for path in sorted(songs_dir.iterdir()):
        if path.is_file() and SONG_FILE_RE.match(path.name):
            paths.append(path)
    return paths


def load_songs_directory(songs_dir: Path) -> tuple[list[Song], list[str]]:
    if not songs_dir.exists():
        raise SongValidationError([f"{songs_dir}: songs directory does not exist"])
    if not songs_dir.is_dir():
        raise SongValidationError([f"{songs_dir}: songs path is not a directory"])

    song_files = iter_song_files(songs_dir)
    if not song_files:
        raise SongValidationError([f"{songs_dir}: no song files found"])

    songs: list[Song] = []
    warnings: list[str] = []
    errors: list[str] = []
    songs_by_number: dict[int, Path] = {}

    for path in song_files:
        try:
            song, song_warnings = parse_song_markdown(path)
        except SongValidationError as exc:
            errors.extend(exc.errors)
            continue

        existing_path = songs_by_number.get(song.number)
        if existing_path is not None:
            errors.append(f"duplicate song number {song.number}: {existing_path} and {path}")
            continue

        songs_by_number[song.number] = path
        songs.append(song)
        warnings.extend(song_warnings)

    songs.sort(key=lambda song: song.number)

    if songs:
        missing_numbers = [
            number
            for number in range(songs[0].number, songs[-1].number + 1)
            if number not in songs_by_number
        ]
        if missing_numbers:
            warnings.append(f"missing song numbers: {', '.join(str(number) for number in missing_numbers)}")

    if errors:
        raise SongValidationError(errors)

    return songs, warnings


def render_song_markdown(song: Song) -> str:
    lines = [
        "---",
        f"number: {song.number}",
        f"title: {yaml_quote(song.title)}",
    ]
    if song.aliases:
        lines.append("aliases:")
        lines.extend(f"  - {yaml_quote(alias)}" for alias in song.aliases)
    lines.append("---")
    lines.append("")
    lines.append(song.lyrics)
    return "\n".join(lines).rstrip() + "\n"


def build_dataset(songs: list[Song]) -> dict[str, Any]:
    return {
        "schemaVersion": 1,
        "songs": [
            {
                "number": song.number,
                "title": song.title,
                "aliases": song.aliases,
                "lyrics": song.lyrics,
                "stanzas": split_stanzas(song.lyrics),
            }
            for song in sorted(songs, key=lambda song: song.number)
        ],
    }


def write_dataset_json(output_path: Path, dataset: dict[str, Any]) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(
        json.dumps(dataset, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def parse_all_songs_index(text: str) -> dict[int, str]:
    first_heading = ALL_SONGS_HEADING_RE.search(text)
    if first_heading is None:
        raise SongValidationError(["all_songs.md: no song headings found"])

    index_text = text[: first_heading.start()]
    titles_by_number: dict[int, str] = {}
    for raw_line in index_text.splitlines():
        line = unescape_markdown(raw_line.rstrip())
        if not line.strip() or line.startswith("**ÍNDICE**") or line.startswith("**Primeiro verso"):
            continue
        match = INDEX_ENTRY_RE.match(line)
        if not match:
            continue
        title = match.group(1).strip()
        number = int(match.group(2))
        titles_by_number[number] = title
    return titles_by_number


def parse_all_songs_document(path: Path) -> tuple[list[Song], list[str]]:
    text = path.read_text(encoding="utf-8")
    titles_by_number = parse_all_songs_index(text)
    matches = list(ALL_SONGS_HEADING_RE.finditer(text))
    if not matches:
        raise SongValidationError([f"{path}: no song headings found"])

    songs: list[Song] = []
    warnings: list[str] = []
    seen_numbers: set[int] = set()

    for index, match in enumerate(matches):
        number = int(match.group(1))
        if number in seen_numbers:
            raise SongValidationError([f"{path}: duplicate song heading for number {number}"])
        seen_numbers.add(number)

        heading_title = canonicalize_heading_title(match.group(2))
        next_start = matches[index + 1].start() if index + 1 < len(matches) else len(text)
        lyrics_body = canonicalize_lyrics(text[match.end() : next_start])
        if not lyrics_body:
            raise SongValidationError([f"{path}: song {number} has no lyrics"])

        lyrics = build_lyrics_from_heading(heading_title, lyrics_body)
        index_title = titles_by_number.get(number)
        title = index_title or heading_title
        aliases: list[str] = []
        if not index_title:
            warnings.append(f"{path}: no index title found for song {number}; using heading title")
        elif heading_title and not titles_equivalent(index_title, heading_title):
            aliases.append(heading_title)

        songs.append(Song(number=number, title=title, aliases=aliases, lyrics=lyrics))

    songs.sort(key=lambda song: song.number)
    missing_numbers = [
        number for number in range(songs[0].number, songs[-1].number + 1) if number not in seen_numbers
    ]
    if missing_numbers:
        warnings.append(f"{path}: missing song numbers: {', '.join(str(number) for number in missing_numbers)}")

    return songs, warnings


def build_lyrics_from_heading(heading_title: str, lyrics_body: str) -> str:
    if not heading_title:
        return lyrics_body
    if is_non_lyric_heading(heading_title):
        return lyrics_body
    first_line = next((line for line in lyrics_body.splitlines() if line.strip()), "")
    if titles_equivalent(first_line, heading_title):
        return lyrics_body
    return canonicalize_lyrics(f"{heading_title}\n{lyrics_body}")


def is_non_lyric_heading(heading_title: str) -> bool:
    return bool(re.match(r"^Salmo\s+\d+", heading_title, re.IGNORECASE))


def canonicalize_heading_title(title: str) -> str:
    return unescape_markdown(title).strip()
