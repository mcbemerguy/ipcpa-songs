# Purpose

Build an easy-to-use Android app for browsing church song lyrics during services.

## Product Direction

- **Platform:** Android first
- **Distribution:** Google Play Store
- **Architecture:** local-only app with no backend
- **Data model:** songs are bundled with the app at build time
- **Update model:** song changes are made in project source data and released through a new app version
- **Repository strategy:** keep the production song catalog in a separate private repository; the public repository ships a demo catalog only

## Functional Requirements

- **Easy installation and use on Android devices**
- **Browse songs in fixed numerical order**
- **Search songs by number**
- **Search songs by first verse or displayed title**
- **View full song lyrics clearly on mobile devices**
- **Preserve backward compatibility with the existing physical songbook numbering**

## Reader Experience

- **Reader-first default screen** with a fixed top header
- Header shows the **current song number and title** plus **previous** and **next** actions
- The lyrics area should use the **full available width**; avoid permanent side rails on phones
- Song browsing and search are unified in a **single right-side overlay panel**
- The reader shows **floating bottom-right buttons** for the song browser and dark/light theme toggle
- Opening the song browser shows the **full song list centered on the current song**
- The song browser header contains a **close/back affordance** and a **search field**
- Empty query shows the full list; typing filters that same list by number, title, aliases, and lyrics
- Selecting a song from the browser closes the panel and returns to the reader
- Android system back should **close the browser panel first** before leaving the reader
- Song changes should use a lightweight **horizontal slide transition** and **reset the lyrics scroll to the top**
- Lyrics font size should support **pinch-to-resize** and persist locally

## Data and Content Rules

- **Song number is the canonical identifier**
- **Displayed title may be the first verse, matching current church usage**
- **Public demo source:** `songs/*.md`
- **Private production source:** `private/songs/*.md` in a private repo or local ignored workspace
- **Public bundled dataset:** `generated/songs.public.json`
- **Private bundled dataset:** `generated/songs.private.json`
- **The app prefers the private bundled dataset and falls back to the public demo dataset**
- **The song catalog is versioned with the app release**
- **No in-app content editing is required**
- **No remote song download or synchronization is required**
- **The app should work fully offline after installation**

## Technical Direction

- **Recommended framework:** Flutter
- **Approved alternative:** Kotlin + Jetpack Compose
- **Storage approach:** bundled local dataset generated from markdown song files
- **Public generation path:** `songs/*.md` → `generated/songs.public.json`
- **Private generation path:** `private/songs/*.md` → `generated/songs.private.json`
- **Local persistence:** store lightweight reader preferences only, such as theme mode, last selected song, and lyrics font size

## Out of Scope

- **Custom backend or server infrastructure**
- **Admin panel or content management system**
- **User accounts or authentication**
- **Cloud sync**
- **Runtime song updates without publishing a new app version**
- **PWA or browser-first deployment**
- **iOS-specific optimization for the initial release**
