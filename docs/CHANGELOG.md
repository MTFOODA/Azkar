# سجل تغييرات ذكر و صدقة

## ١٫٢٫٠ · ٣١ ديسمبر ٢٠٢٦

- توحيد الاسم على الهاتف والموقع وأدوات الشاشة وبطاقات المشاركة، مع الحفاظ على روابط الصفحات القديمة.
- تعريب فهرس المصحف وخيارات حساب الصلاة وعناوين التنبيهات، واستبدال تفاصيل التشغيل ورسائل الأعطال التقنية بإرشادات عربية.
- عرض الألوان في لوحة الإدارة من خلال عينات ودرجات قابلة للتعديل، وإخفاء بريد المشرف من القائمة.
- تفعيل بوصلة آيفون عند فتح القبلة وإزالة طلب الموقع الدائم، وفحص حزمة التطبيق وأدوات الشاشة على نظام ماك.
- تقليل الأصول المضمّنة وحذف اعتماد الأيقونات الزائد، وتوفير نسخ أندرويد منفصلة للأجهزة المختلفة.

## سجل المراحل السابقة

تصف الملاحظات التالية الإصدارات وقت اختبارها. راجع الصفحة الرئيسية للمزايا المتاحة الآن.


## 2026-12-29 — Quran and worship expansion checkpoint

- Added implementation plan, status tracker, source verification record, handover, testing checklist, and known-issues log before application code changes.
- Recorded current Quran asset hashes and available source/licensing evidence.
- No application code or religious dataset was changed in this checkpoint.
- Added an offline Quran index/reader with surah and verse-text search, saved ayah bookmarks, last-read location persistence, Quran home entry, and an in-app sources page. Canonical Quran JSON remained unchanged.
- Added focused persistence/search tests. Full post-change suite passed (353 tests).
- Analysis and Flutter Web release build passed.
- Added an optional sequential post-prayer Quran reading page and local cycle/session cursor with explicit completion, unfinished-session resume, cross-surah indexing, and cycle restart. Added duplicate-completion and final-ayah boundary tests; latest full suite passed (355 tests).
- Latest Web release build passed after sequential reading integration.
- Added a dedicated Quran bookmarks page with direct return to the selected ayah.
- Web release build passed after the bookmarks route was added.
- Added the daily worship summary with seven equal goals, local morning/evening Quran records, user-selected N/A states, historical date navigation, seven-day chart, 30-day heatmap, averages and consistency count. Prayer completions continue to use the existing local state machine.
- Added the electronic Tasbeeh page and home card with nine Dhikr options, transactional increments, independent reset baselines, optional haptics, personal target and daily event history.
- Full regression suite passed (360 tests), analysis passed and Web release build passed after dashboard/Tasbeeh integration.
- Added authenticated notification center and home notification action. The page reports registered schedules without claiming delivery/read history.
- Added calculated Ramadan timetable and ambient scene using the saved prayer location and calculation method. The date is explicitly estimated; Fajr and Maghrib drive Imsak/Iftar.
- Added source-aware Tafsir metadata/repository and external KSU navigation without bundling an unverified edition.
- Home now has exactly three added feature cards for Ramadan, electronic Tasbeeh and post-prayer Quran, plus authenticated worship and notification shortcuts.
- Added Ramadan grouping and Tafsir source tests. Final full regression suite passed (364 tests); analysis passed; Web release and Android debug builds passed. Screenshot review remains blocked.
- Tasbeeh haptics now persist locally across page visits. The optional Quran program now shows recent completed sessions and estimated days at five completed sessions per day.
- Added adjustable Quran reader text size with a widget test. Final full suite passed (365), analysis passed, and Web release plus Android debug builds passed.

## 2026-12-29 - Final audit fixes

- Added a device-local guest identity for prayer tracking, reminder preferences, location, and local notifications; selected guest routes now work without creating remote account sync.
- Embedded the local daily worship summary on Home and made the Quran Home card resume the saved surah and ayah.
- Persisted Quran reader text scale from 75% to 150% in the local reading store.
- Final `flutter analyze`, 365-test suite, Android debug build, and Web release build passed.
- Physical testing remains blocked by ADB startup failing to create `\\.android`; no device was enumerated and no app data was changed.

## 2026-12-29 - Native widgets and settings

- Added five RemoteViews launcher providers for daily worship, Quran continue, Ramadan, Electronic Tasbeeh and post-prayer Quran; kept the original prayer and remembrance providers.
- Added a versioned, account-namespaced Flutter-to-Android snapshot bridge and per-instance native widget settings. Tasbeeh widget actions are queued natively and applied idempotently through the existing local event store.
- Added a two-tab Widget Settings page with persisted in-app visibility/order/size/theme/text/details/animation preferences, previews, reset controls, native instance configuration and Android pin requests.
- Added layout-order persistence and Tasbeeh action idempotency tests. Fixed a reload bug that previously restored default widget order.
- `flutter analyze`: no issues; `flutter test`: 368 passed; Android demo debug APK and Web release builds passed.
- Installed the APK on Xiaomi / Android 17 using `adb install -r`; Android reports all seven providers registered. Touch injection is still denied by `INJECT_EVENTS`, so system picker/add/action/resize tests await manual interaction.
