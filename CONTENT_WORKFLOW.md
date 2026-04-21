# Content Workflow

## Public and Private Split

- This public repository tracks only a **demo catalog**.
- The full production catalog should live in a **separate private repository** or in a local ignored folder such as `private/songs/`.
- Both catalogs use the same markdown schema and generation script.

## Authoritative Sources

- **Public demo source:** `songs/NNNN.md`
- **Private production source:** `private/songs/NNNN.md`
- `number` is the canonical identifier.
- Filenames use at least 4 digits of zero padding.

## Song File Schema

Each song file uses YAML frontmatter plus a markdown body.

```md
---
number: 68
title: 'Sample song title'
aliases:
  - 'Alternate title'
---

First stanza line 1
First stanza line 2

Second stanza line 1
...
```

## Rules

- Required frontmatter fields: `number`, `title`
- Optional frontmatter field: `aliases`
- Lyrics stay in the markdown body
- Keep one blank line between stanzas
- Keep the sung text in the body even when it matches the display title

## Commands

- **Build the public demo dataset**
  - `python3 scripts/build_songs_json.py`
- **Build the private production dataset locally**
  - `python3 scripts/build_songs_json.py --songs-dir private/songs --output generated/songs.private.json`
- **Migrate a legacy private source file if needed**
  - `python3 scripts/migrate_all_songs.py --input private/all_songs.md`

## Generated Output

- `generated/songs.public.json` is the tracked public demo dataset
- `generated/songs.private.json` is a local ignored private dataset
- The app prefers the private dataset when present and falls back to the public demo dataset
- Both JSON files use the same schema:
  - `schemaVersion`
  - `songs[]`
  - per song: `number`, `title`, `aliases`, `lyrics`, `stanzas`
