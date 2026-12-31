# Quran, Worship Tracking, and Ramadan Expansion Plan

> Historical design notes. The [release overview](../README.md) lists the current features and platforms.


Updated: 2026-12-29

## Architecture and preservation

- Flutter app with Riverpod, GoRouter and Sembast/IndexedDB. Private Quran, worship and Tasbeeh history stays local.
- Reuse the existing `PrayerCalendar`, prayer completion state machine, reminder scheduler and local database.
- Keep the bundled Quran JSON unchanged. Existing dirty changes to `pubspec.lock`, Android Gradle files, and Supabase paths must be preserved.
- No AGENTS.md instructions were found in the workspace during inspection.

## Requirement matrix

| Requirement | Status | Implementation and acceptance evidence |
|---|---|---|
| Quran complete text, counts, source and integrity | In Progress | Offline dataset, 114 surahs/6,236 ayahs, structural checks, SHA-256 and Tanzil attribution exist. Independent complete text comparison remains. |
| Quran reader, search, bookmark and resume | Implemented | RTL reader, derived-key search, local stable ayah position and multi-bookmarks, bookmark page and tests. |
| Quran index metadata and font controls | In Progress | Surah index, Amiri rendering and adjustable text size exist. Juz/page and Makki/Madani metadata remain. Metadata license and exact local font provenance are unresolved. |
| Tafsir source-aware UI and navigation | Implemented with limitation | Tafsir source model/repository and external KSU reader link exist. Full Arabic Ibn Kathir remains blocked until edition coverage and redistribution permission are verified. |
| Seven-goal worship dashboard | In Progress | Existing five-prayer state machine plus local morning/evening Quran goals, equal score, N/A denominator, date selection, bars, heatmap and averages. More correction/widget-level verification remains. |
| Notification center and schedules | In Progress | Authenticated category controls, permission/settings links and registered schedule count use the existing engine. OS delivery/read history is unavailable; per-prayer, Quran and Suhoor/Iftar categories are absent. |
| Ramadan/Imsakiyah | Implemented, estimated | Saved location and prayer method, calculated Hijri month, Fajr/Imsak, Maghrib/Iftar, countdown and reduced-motion scene. No official moon-sighting confirmation. |
| Electronic Tasbeeh | In Progress | Local transactional events, independent selected/day reset baselines, daily history, target, Dhikr choices and persisted haptics. Visual check remains. |
| Post-prayer Quran program | In Progress | Optional local sequential cursor, date/prayer session, explicit completion, resume, cycle restart, recent history and estimated days. Prayer-triggered launch remains. |
| Home integration | In Progress | Exactly three new feature cards: Ramadan, electronic Tasbeeh and post-prayer Quran. Quran entry plus authenticated worship/notification shortcuts exist. Responsive visual check remains. |
| Verification and handover | In Progress | Full suite passed (365); analysis and final Web/Android builds passed. Screenshot inspection and package resolution remain. |

## Data and persistence decisions

- Quran IDs use `(surahNumber, ayahNumber)`. Canonical displayed text is never normalized; search uses a separate derived key.
- Local additions use existing database infrastructure and deterministic keys. Prayer completion remains owned by its existing state machine.
- Tasbeeh increments are transactionally recorded; reset operations move independent baselines without deleting history.
- Ramadan dates and prayer times come from the existing AlAdhan service and selected calculation method. Display them as calculated estimates.
- Tafsir source metadata is separate from commentary. Never imply that an external edition is bundled or licensed for redistribution.

## Source checkpoints

- Tanzil terms, existing Quran hashes, AlAdhan method metadata, ESA availability, and unresolved Tafsir/font/metadata evidence are recorded in `RELIGIOUS_CONTENT_SOURCES.md`.
- Do not add metadata or commentary until its edition, full coverage and reuse terms are established.

## Phase status

| Phase | Status | Remaining work |
|---|---|---|
| 0. Inspection and docs | Completed | Preserve original worktree state |
| 1. Quran source and persistence | In Progress | Independent full-text reference comparison |
| 2. Quran UI | In Progress | Verified metadata, font provenance/control, and broader visual checks |
| 3. Tafsir | Blocked | Verify full edition and redistribution permission |
| 4. Prayer schedule and notifications | In Progress | Category gaps and platform schedule limits |
| 5. Worship dashboard | In Progress | Home summary is integrated; more historical correction and dedicated detail views remain |
| 6. Ramadan | In Progress | Visual/device review; official confirmation remains external |
| 7. Tasbeeh | In Progress | Device review |
| 8. Post-prayer Quran | In Progress | Prayer schedule integration |
| 9. Home and accessibility | In Progress | Guest local worship and direct Quran resume are integrated; runtime screenshot review and widget customization remain |
| 10. Verification and final docs | In Progress | Analysis, 365 tests, Web release and Android debug passed; physical device blocked at ADB startup |
