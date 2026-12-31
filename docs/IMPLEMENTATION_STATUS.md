# Implementation Status

## ذكر و صدقة · 1.2.0

The [release overview](../README.md) supersedes the historical entries below. The web and Android builds use Arabic branding, localized account messages and a shared release URL. The iOS build checks the app and WidgetKit extension. See the [iPhone release checklist](IOS_RELEASE.md) for signing, permissions and pending store checks.

Last updated: 2026-12-31

## Daily worship and Mushaf refinement, 2026-12-31 evening

The daily dashboard now has separate prayer, Quran and calendar cards. The same date-based model feeds the day view, activity percentages and widget snapshot. Five prayers each have independent prayer, Tasbeeh and reading marks. Morning and evening portions bring the total to 17. On Fridays only, Al-Kahf raises the total to 18. Excluded goals reduce the denominator. Existing marks are retained, with no implied completion of the newly introduced goals.

A short tap on a mark changes completion in the app. A long press excludes it. The Android widget uses one-way completion actions for all 17 or 18 targets, including while Flutter is closed. Use the app to undo. Tapping a reading mark records the user's confirmation only. The sequential Quran cursor moves when a reading session is explicitly completed in the reader. This also sets that session's matching goal. Friday's Al-Kahf confirmation is separate from the sequential program.

The Quran and program readers now measure the Arabic words and verse numbers at the selected zoom and screen width. They balance the lines, cap added spacing and retain tap and long-press character offsets.

## Earlier Android and reader follow-up

- Home links directly to the owner's memorial sites, including creation of additional sites. Sign-in remains required for management. The compact prayer row and the separate Qibla card retain individual completion actions and the device compass starts when the page opens.
- The optional in-app cards are worship and Ramadan. The home Tasbeeh shortcut and the dedicated counter remain. Android offers prayer times, daily adhkar, memorials, worship goals, Tasbeeh and Ramadan. Reading and program launcher widgets have been retired while their reading data and app routes remain available.
- In widget settings, use the edit control to choose the daily adhkar windows. The native flipper requests a ten-second interval while visible. The launcher or power management can suspend it. Tasbeeh defaults to 33 per phrase, supports custom targets and uses outward-facing previous and next controls.
- Configure morning and evening portions in the notification center. The two full reading reminders are opt-in. Prayer actions use background processing on Android. Confirming a prayer can post the next portion, and postponing requests one retry ten minutes later. Reading progress advances on explicit completion. Android may delay inexact alarms.
- Launcher actions retain their account and original timestamp. The app imports pending goal completions and counter increments when active. The post-prayer Tasbeeh consumer merges duplicate reminders within one minute and skips reminders overdue by more than ten minutes. This does not discard the completion itself.
- The reader uses one continuous Arabic paragraph, even when opened at a saved verse. Zoom is normalized to 80–150% in steps of ten. The top and bottom controls navigate between surahs. Basmala remains verse one in Al-Fatiha, is absent before At-Tawbah and is set separately for the other surahs.

The previous matrix records earlier milestones. See the dated Android checks below the UI verification heading for the latest evidence.

See [UI verification](UI_VERIFICATION.md) for the visual redesign and current runtime evidence. The physical-device captures from December 29 predate the redesign.

## Requirement matrix

| Requirement | Status | Evidence / remaining work |
|---|---|---|
| Quran text integrity, attribution and offline reader | In Progress | 114/6,236 structure, hashes, reader, search, bookmarks and resume are implemented. Independent full-text reference comparison remains open. |
| Quran index metadata, font and reader controls | In Progress | Amiri reader text size now persists locally from 75% to 150%. Juz/page and Makki/Madani data remain pending source terms; font binary provenance remains open. |
| Tafsir models, source-aware interface and navigation | Implemented with source limitation | `TafsirSource` and `TafsirRepository` model external KSU navigation; no licensed complete edition is bundled. |
| Worship tracking (five prayers plus two Quran goals) | In Progress | Existing prayer state machine plus local morning/evening goals, seven-goal score, date history, N/A denominator, chart and heatmap. More historical correction/widget coverage remains. |
| Notification center and schedules | In Progress | Home bell and authenticated center expose existing categories, permission/settings links and actual registered schedule count. Account-scoped notification interactions and local review flags are grouped by year, month, week and day. OS delivery history, per-prayer toggles, Quran and Suhoor/Iftar schedules are unavailable. |
| Ramadan timetable and environment | Implemented, estimated | Saved location/calculation method, calculated Hijri month, Fajr/Imsak and Maghrib/Iftar, countdown and reduced-motion ambient scene. No official moon-sighting confirmation. |
| Electronic Tasbeeh | In Progress | Local event transactions, daily totals/history, independent reset baselines, target, Dhikr selection and persisted haptics preference. Visual/device review remains. |
| Post-prayer Quran program | In Progress | Optional local sequential cursor, prayer/date session, explicit completion, partial resume, cycle restart, recent completed history and estimated days at five sessions/day. Prayer-time-triggered launch remains. |
| Home/dashboard integration | Implemented; physical visual review partial | Home applies persisted widget ordering, visibility, size, theme, and appearance preferences with editor previews. An Android Widget Settings screen was captured. |
| Native widgets and unified settings | Implemented; launcher interaction unverified | Five providers plus the original prayer/remembrance widgets are registered with Android. Two-tab settings, per-instance configuration, preview, restore defaults, and pin requests are present. Device taps and picker tests are blocked by `INJECT_EVENTS`. |
| Verification and delivery | In Progress | `flutter analyze` clean, 368 tests passed, Android demo debug APK and Web release built. Phone launch/settings route and provider registration verified; picker/action/resize tests await manual input. |

## Completed slices

- Quran data/source checkpoint, offline reader, derived-key search, local stable-ID bookmarks and reading position, dedicated bookmarks page, optional sequential program.
- Seven-goal worship summary with local Quran goal/N/A state, date navigation, weekly bars, 30-day heatmap, averages and consistency count.
- Expanded local Tasbeeh event store and UI with selected-Dhikr and daily-total baselines, target and history.
- Authenticated notification center, home notification action and Ramadan page based on the existing prayer calendar.
- Source-aware Tafsir repository contract and external-source page.

## Source and platform blockers

- A complete Arabic Ibn Kathir edition and redistribution license are not verified. Keep full offline Tafsir blocked.
- Tanzil metadata license for Juz/page and revelation classification has not been confirmed; do not bundle those values yet.
- The specific bundled Quran font file has not been tied to a verified upstream release/license.
- Notification APIs do not provide trustworthy delivered/read history. The center reports registered schedules only.
- AlAdhan Hijri dates are calculated estimates; local Ramadan confirmation can differ.

## Latest evidence

- `flutter test`: passed, 368 tests.
- `flutter analyze`: passed, no issues.
- `flutter build apk --debug --dart-define=AZKAR_DEMO_MODE=true`: passed and installed with `adb install -r` (existing app data preserved).
- `flutter build web --release`: passed.
- Test device (Xiaomi 2506BPN68G, Android 17) is authorized and awake. Azkar launched in offline demo mode; Widget Settings screenshot: `docs/screenshots/android/widget-settings-current.png`.
- Android `dumpsys appwidget` reported both original providers and all five new providers.
- `adb shell input tap` remains rejected with Android `INJECT_EVENTS`; picker/add/resize/action interactions are not claimed.
- Current Azkar-PID log capture contains no Flutter/AndroidRuntime errors.
- `flutter pub get --offline --enforce-lockfile` resolved and reached package download but was interrupted after it stalled. The pre-existing `pubspec.lock` content was preserved; package resolution is not recorded as passed.

See `IMPLEMENTATION_PLAN.md`, `RELIGIOUS_CONTENT_SOURCES.md`, `TESTING.md`, and `KNOWN_ISSUES.md` for detail.

## Native widget implementation update (2026-12-29)

- Home now shows the local seven-goal worship summary and resumes the Quran at its persisted surah/ayah.
- Guest worship/reminder/location/notification data uses a dedicated device-local namespace and avoids remote sync until an account is signed in.
- Quran reader scale (75%-150%) now persists in the local Quran store.
- Final validation after widget work: `flutter analyze` clean, `flutter test` 368 passed, demo `flutter build apk --debug` passed, and `flutter build web --release` passed.
- ADB works with explicit Android user-home variables. Installation used `adb install -r`, preserving data; no app was uninstalled or cleared.
- All five new native providers plus the two original providers are registered with Android. Unified settings and persisted in-app layout controls are implemented.
- Widget picker display, adding, resize, instance actions, and notification delivery remain unverified because Android rejects injected taps even while awake. See `PHYSICAL_DEVICE_TESTING.md`.

## Android release verification checkpoint

The user reported a Flutter assertion on the launcher tab. In widget_settings_page.dart the reload callback returns the Future assigned to _instances. The bookmarks page has the same pattern. Device discovery currently returns no USB device. Guest testing only, since dev and production reference the same Supabase URL.


## 2026-12-31 · Prayer sessions and source selection

- A completed Quran session updates its reading cursor and matching prayer, morning or evening goal in the same local transaction. The home view and Android widget refresh on completion.
- Prayer tasbeeh tracks the four core phrases by day, account and prayer. The Android launcher can complete the set offline. Pending actions replay by ID. A chosen prayer expires at the next automatic window. Each phrase offers 3, 7, 10, 33, 50 or 100 repetitions. Further phrases are optional.
- Home includes an offline library with individual book loading. Owner and admin editors, memorial dedications and custom reminders use selections. Authentication and search remain available. The local and Supabase Flutter writers validate religious card text and references, allowing stored cards to retain their content on style-only edits.
- This update changes no server policies or historical rows. It cannot restrict direct requests from older or independent clients. See RELIGIOUS_CONTENT_SOURCES.md for coverage and editions.


## Android and Web 1.1.0

- Authentication uses Supabase Auth. Query fields search local data and are length limited. Supabase table filters receive values through the SDK and RPCs receive parameter maps. Avoid interpolating search queries into PostgREST filter syntax. Apply access control on the database independently of client validation.
- Tap a verse's Tafsir action or long-press a verse. Read Saadi or Ibn Kathir directly in the app. Internet is needed for uncached verses. The app keeps up to eight recently opened commentaries in memory.
- The Android worship widget draws its default background from packaged vector resources. Custom backgrounds, text scaling and the 17/18 goal layouts remain supported. Changed snapshots are coalesced for rapid tasbeeh taps.
- Public APKs require Android 7.0 or newer on arm64-v8a, armeabi-v7a or x86_64. Use the universal file if the architecture is unknown. The phone used for development has a different certificate from production. Never uninstall a development build just to replace the certificate without backing up its local data.

## Production link correction in 1.1.1

- The active Worker serves https://azkar-sadaqa.mtfooda.workers.dev. Use this origin for memorial sharing, recovery callbacks, Android app links and site metadata. The former hostname failed DNS resolution. No account-wide subdomain change was made.
- Release code 6 supersedes code 5 so an existing public install can update in place. Confirm the Supabase redirect allowlist for the current origin before relying on email confirmation and recovery.
