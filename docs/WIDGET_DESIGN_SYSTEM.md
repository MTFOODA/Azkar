# Widget design updates on 2026-12-31

> Historical design notes. The [release overview](../README.md) lists the current features and platforms.


The in-app settings list contains worship and Ramadan. Tasbeeh remains available through a single home shortcut and the interactive Android counter. Launcher widgets are prayer times, daily adhkar, memorials, worship, Tasbeeh and Ramadan.

Prayer times and Ramadan use the same sky renderer. Prayer cells start on the right with Fajr. The active and upcoming cells have distinct fills. The Tasbeeh control places next on the left and previous on the right. Explicit left-to-right direction marks protect the two chevrons from RTL glyph mirroring. Static launcher typography uses bounded labels with accessibility descriptions, and the clock remains live.

The worship widget uses five columns ordered from Fajr on the right through Isha on the left. Each column has prayer, Tasbeeh and Quran portion buttons. The last row contains the morning and evening readings, plus Al-Kahf on Friday. A right-to-left strip tracks one segment per applicable action. Existing exclusions reduce the denominator. The in-app dashboard transposes this layout for larger touch targets and separates daily Quran readings and the 30-day activity calendar into their own cards. Taps update the local widget immediately and queue an account-scoped completion with the action time. The main application drains and acknowledges successful imports. The independent daily adhkar flipper requests a ten-second interval during its configured morning, evening and general periods.

Older design notes follow.

## Android release verification checkpoint

The user reported a Flutter assertion on the launcher tab. In widget_settings_page.dart the reload callback returns the Future assigned to _instances. The bookmarks page has the same pattern. Device discovery currently returns no USB device. Guest testing only, since dev and production reference the same Supabase URL.

Original widget_background and widget_border use #173E35, 24dp corners, 1dp #9CA3AF stroke. Preserve the original artistic surfaces and use the same geometry for feature cards. Ramadan uses calculated prayer boundaries and an illustrative sky.
