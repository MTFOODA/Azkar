# Companion interface checkpoints

## 2026-12-31 evening update

The updated release installed in place. The original distribution APK has SHA-256 `975f21944b25d22b19abc7d98fc817b9d1f1a876e235652eb294c473659a5c03`. The phone uses a separately signed copy with the existing development certificate and SHA-256 `49341a221ef683175ae98bca617438dc6fd5e279e92a1f254ec227778a131261`. Analysis of lib and test passed without issues.

The full test suite passed with 394 tests, including the 17 and 18 goal dates, independent Tasbeeh and reading actions, excluded targets, persistence and a narrow layout check. The test database is isolated. No live worship records were created for testing. Automated gestures on the real progress screen were blocked by the approval review because they could change personal records. The Android check of that page used a read-only capture.

On the connected handset, inspected Al-Baqarah from verse one at [80%](screenshots/android/maq-eight.png), [90%](screenshots/android/maq-nine.png), [100%](screenshots/android/maq-ten.png), [110%](screenshots/android/maq-eleven.png), [120%](screenshots/android/maq-twelve.png), [130%](screenshots/android/maq-thirteen.png), [140%](screenshots/android/maq-large.png) and [150%](screenshots/android/maq-largest.png). The starting zoom of 150% was restored. These development captures preceded the final stop-sign and last-line adjustments. Automated checks cover bounded spacing and character offsets at all eight scales.

On the installed release, [Al-Baqarah at 150%](screenshots/android/final-baqarah.png) retained the paired stop signs with the corresponding words. The [progress dashboard](screenshots/android/final-summary.png) and [native widget preview](screenshots/android/final-worship-widget.png) showed matching totals and percentages. No button on the progress dashboard was pressed. The Friday case used the isolated date test because the handset was on Thursday.

The [initial daily grid](screenshots/android/matrix-main.png) showed today's actual progress. The [initial Android preview](screenshots/android/matrix-native.png) verified five independent columns with Fajr at the right and two daily reading controls. The final build adds a segmented progress indicator. On Friday the daily row includes an extra Al-Kahf button. Reader completion and launcher confirmation are separate, so a tap on the launcher cannot advance the sequential Quran cursor.

## Earlier Android verification on 2026-12-31

- The complete suite passed with 390 tests. Static analysis of lib and test returned no issues. Android debug and release APK builds succeeded using the production client configuration.
- The Android 17 handset accepted the update in place with the existing development certificate. The distribution APK remains signed separately. The SHA-256 digest for app-release.apk is `F08F704E94CEE1EF1AD6713E166977F0426D1525194A2426099C172327E47C56`. The installed app-device-release.apk digest is `C3A6A9D15B32A18B0A1FE298187F60AB7F52EBC7DEE6890D5C7AF4013DCD7589`.
- Verified live device heading on opening Qibla without moving a slider or tapping an activation button. The first fresh-only location request occasionally timed out. The final release can start with clearly labelled cached coordinates and update automatically. See [automatic compass](screenshots/android/dec-live-start.png). Tests also cover a disabled location service and switching to a fresh fix.
- Verified [Al-Fatiha at 100%](screenshots/android/dec-base.png), [110%](screenshots/android/dec-up.png), [120%](screenshots/android/dec-zoom.png) and Al-Baqarah 255 at [130%](screenshots/android/dec-big.png) and [150%](screenshots/android/dec-max.png). The selected ayah remained in view without splitting the paragraph. The test returned the zoom to 100%. The preceding phone check covered top navigation in both directions and bottom controls.
- Verified the compact home prayer strip, separate Qibla entry and import of queued launcher activity. The active account had no remaining pending imports after synchronization. Widget checks included right-aligned Fajr, distinct prayer accents, worship targets and rotation of daily adhkar.
- The launcher did not allow automated paging to the installed counter. The [native Tasbeeh preview on the handset](screenshots/android/dec-arrow-render.png) rendered the same RemoteViews with the left chevron pointing left and the right chevron pointing right. Also reviewed the [compact counter](screenshots/android/dec-counter-compact.png) and [daily adhkar preview](screenshots/android/dec-adhkar-native.png). No counter value was changed for this check.
- Android action channel tests verified background buttons, one retry, the next reading alert and account isolation. A replay and simultaneous-completion test checked Tasbeeh deduplication. No prayer was submitted on the user's behalf. Real alarm timing and notification delivery at the next prayer remain unverified.

## Earlier prototype inspection

The [published Figma reference](https://yield-minus-90493355.figma.site/#home) was inspected in headless Edge using Playwright. Local inspection outputs are in the ignored build/inspection directory. The reference routes cover home, Quran and index, tafsir, remembrances and supplications, counter, Ramadan, qibla, activity, memorial prayers and alerts. Captures include mobile, tablet, desktop, night and festive states.

## Integration

The Flutter shell shares color roles, fonts, spacing, transitions and navigation. Cairo imagery comes from the published reference. The notification history retains up to 250 local interactions per account, with time and category only. It cannot reconstruct past notification deliveries. Data services and authentication continue to use the existing providers.

## Review on December 30

- The published reference was opened in an isolated browser and explored through the navigation drawer. Desktop uses a right rail. Compact screens have a drawer and a persistent toolbar. Authentication and owner/admin paths retain their existing access checks.
- The shared surface covers account access, worship, reading, reminders, public collections and widget settings. Owner, admin and personalized memorial pages retain their configurable themes.
- The home card uses locally supplied prayer dates, calculation method and times. An empty local profile is prompted for a location. The compass explicitly labels its Cairo demonstration when no coordinates are available.
- The reader opens the last position by default. The tune button opens the index and search. Tap text to highlight and save, tap a verse number to bookmark, and hold text to open the source sheet. Al-Fatiha includes the numbered basmala, 112 openings are separate and At-Tawbah has none. The reader renders the supplied Quran text locally. [Ibn Kathir](https://quran.ksu.edu.sa/tafseer/katheer/sura112-aya1.html) and [Al-Saadi](https://quran.ksu.edu.sa/tafseer/saadi/sura112-aya1.html) open on the relevant verse at King Saud University. The app contains no redistributed commentary.
- The notification review state describes entries opened or acted on in Azkar. It is per account and device. It does not assert that Android delivered any particular scheduled notification.
- The Edge checks used a disposable guest context. Browser geolocation was simulated at 30.0444, 31.2357 to exercise the real permission flow, existing prayer service and Ramadan calculations without exposing the owner's coordinates. No live account credentials were entered. The UI checks cover the drawer, selected filters, local counter, verse popup, text scaling, day grid and theme switching.
- A 600 px high registration window exposed a clipped first view of the submit action. The shared sign-in frame now uses a compact heading at short heights. At 320 px the Quran controls move below the title and allow wrapping.
- Native Windows compilation was blocked by Flutter's plugin symlink check on this host. No OS settings were changed. Desktop comparisons use Edge. Physical phone verification of the redesign was deferred by request. Existing Android evidence concerns the preceding build.

## Checks and artifacts

[Open the offline comparison gallery](screenshots/companion/index.html). It includes 15 pairs of reference and Flutter screenshots. Additional captures show 320 px and tablet layouts, registration, ayah search and reading states, devotional filters, calendar selection, widget settings and counter interaction. A shareable local copy is in `build/azkar-ui-review.zip`.

- `flutter analyze --no-pub lib test` reported no issues. The subsequent change to desktop counter input also passed targeted Dart analysis.
- `flutter test --no-pub --reporter expanded` passed all 381 tests including the new contrast, reduced motion, qibla and history isolation cases.
- `flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --no-pub --dart-define-from-file=config/production.json` built the local Edge release. No website was deployed.
- Compared the same toolbar region on mouse hover, held press, transition and settled theme. Drawer navigation reached the reader, long press opened the matching verse, and scroll advanced the visible index. The browser counter initially ignored mouse dragging. After enabling mouse input on the horizontal pager, drag advanced to the second dhikr, the next arrow advanced to the third, and two taps produced a count of two. Keyboard controls and touch are available through Flutter widgets. Native touch, sensors and launcher behavior are still pending for this design.
- Visual comparison used widths of 320, 390, 800 and 1366 CSS pixels, including an 800 by 600 registration view. This is a sample of interactions and device sizes, not exhaustive pixel verification.

## Android release artifact

The locally built `build/app/outputs/flutter-apk/app-release.apk` passed ZIP integrity and Android SDK `apksigner verify` (v2). All three packaged Flutter libraries contain the updated next-dhikr label. SHA-256 for this build is `5ebb576a1f0f09dc8d1fe8363c156737c14225d71d4f126918d2efea13835aa0`. The release uses the existing production configuration and signing setup. No installation, device test or change to an existing installation was performed for the redesigned build. Check the installed signing identity before a future in-place update, since the earlier phone session used a debug-signed build.


## 2026-12-31 · Catalogue and prayer automation

- Flutter analysis for lib and test returned zero issues. All 399 tests passed. The suite exercises session replay, optional additions, manual prayer override expiry, sequential reading goals, catalogue integrity, altered source/text rejection, and the new picker workflows.
- A release-mode APK built with the production configuration was re-signed for the existing Android development certificate. ADB installed it in place on the physical Xiaomi 2506BPN68G at 20:37 Cairo time. The installed app reports 1.0.3. All nine derived data files inside the release APK matched the generation manifest.
- Android smoke screenshots under `docs/screenshots/android/` include `tsb-window.png` (Isha automatically selected, first of four core phrases), `library-menu.png`, `library-hadith.png`, `library-books.png`, `library-book.png` (7,254 Bukhari rows) and `library-record.png` (full text and electronic edition number). The application was returned to Home.
- No real worship completion or remote publication was fabricated to exercise the final tap. The completion paths were tested against an isolated local store. The final launcher checkmark and timing following a real completion remain unverified on this device.


## 1.1.0 release checks

- All 403 Flutter tests passed, including the input validation, request binding and Tafsir response tests. Flutter analysis returned no findings.
- Verified the two remote editions for 1:1, 2:255 and 114:6. Read and scrolled through the Saadi text for Al-Fatiha on the connected Android test phone using a development-signed copy of the release build.
- The public downloads use the certificate checked against GitHub v1.0.2. Run `flutter build apk --release --dart-define-from-file=config/production.json`, save the universal APK into `build/releases/v1.1.0/AZKAR-v1.1.0-android.apk`, then build with `--split-per-abi` and save the three per-ABI APKs in the same directory as `AZKAR-v1.1.0-<abi>.apk`. Run `scripts/verify_android_release.ps1` to verify all of them and produce checksum files. The four downloads use version code 5, min SDK 24. Download sizes in MiB were 38.4 universal, 31.9 arm64-v8a, 30.0 armeabi-v7a and 33.4 x86_64.
- The installed size also depends on Android, extracted libraries, compiled code, databases and caches. A release build on one phone cannot establish support for every launcher or every phone.
