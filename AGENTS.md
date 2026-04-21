# Project Guidelines

- Build for **Android first**.
- Target stack is **Flutter** unless the user explicitly asks to switch; **Kotlin + Jetpack Compose** is the only approved alternative.
- Do **not** introduce a backend, serverless platform, sync service, admin panel, or runtime content API.
- Songs are bundled with the app at build time and the app must remain fully usable offline after install.
- Song updates happen by editing project source data and shipping a new app release through the store; do not design for remote catalog updates.
- Preserve the church songbook numbering. **Song number is the canonical identifier**.
- Treat displayed song title as potentially equal to the first verse; do not assume unique human-readable titles.
- `DESIGN_DOCUMENT.md` is the current product and architecture source of truth.
- `songs/*.md` is the authoritative source for the **public demo catalog**.
- `generated/songs.public.json` is the tracked public app-ready dataset.
- `generated/songs.private.json` is the local private app-ready dataset when present.
- The full production catalog belongs in a separate private repository or local ignored workspace.
- Keep a clear one-way generation path from authoritative sources to generated datasets.
- Prefer decisions that keep future iOS support possible, but do not optimize the initial implementation around iOS-only concerns.

## User Interface Guidelines

- The language of the app is **Brazilian Portuguese**. That includes song titles, lyrics, and any user-facing text.
- The default screen is the **song reader**, not a library-first home screen.
- Keep a **fixed top header** in the reader.
- The header shows the **current song number and title** plus **previous** and **next** actions.
- Previous and next should use a lightweight **horizontal slide transition**.
- Any song change must **reset the lyrics scroll position to the top**.
- The main lyrics area uses **normal vertical scrolling only**.
- Do **not** keep a permanent side song rail on phones; the reader should preserve as much horizontal lyrics space as practical.
- Show a **bottom-right floating song-browser button** in the main reader view.
- Show a **bottom-right floating dark/light theme toggle** adjacent to the song-browser button in the main reader view.
- Opening the song browser should show a **wide right-side overlay panel** above the lyrics.
- The song browser panel should open with the **full song list centered on the current song**.
- The song browser panel header should include a visible **close/back affordance** and a **search text field**.
- The search field lives **inside the song browser panel**, not in the top header.
- An empty browser query shows the full song list; typing filters that same list by number, title, aliases, and lyrics.
- Tapping a song item in the browser panel must **select that song** and return to the reader.
- Touching outside the browser panel must **close** it.
- On Android, the system back action should **close the song browser panel first** before leaving the reader screen.
- Keep reader chrome geometry stable: header height, browser panel width, browser row height, search field height, and floating button sizes should be fixed or tightly bounded rather than content-sized.
- Do **not** let song numbers or titles resize header, browser panel, search field, or floating controls.
- Use **ellipsis truncation** for overflow in non-lyrics UI instead of resizing containers.
- Do **not** rely on hover-style tooltips as a primary mobile overflow solution.
- Header titles and song browser titles should stay on **one line with ellipsis**; search results may use **one or two lines max with ellipsis**.
- Closing the browser returns to the main reader view for the **currently selected song**.
