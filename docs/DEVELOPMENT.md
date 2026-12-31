# ذكر و صدقة · Development

Run the commands below from the repository root.

## Run locally

Create `config/dev.json` from `config/dev.example.json` and fill in the
development project's Supabase URL and publishable key. The credentials file
is ignored by Git. The Edge launch configuration uses the development file. The compact Android task loads the local production configuration.

```powershell
flutter pub get
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run_android_dev.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run_web_dev.ps1
```

### Android on Windows

Select **ذكر و صدقة — Android (compact)** for F5. The Run and Debug links in
`lib/main.dart` use the same launch template. Connect one physical Android
phone. The pre-launch task uses `config/production.json`, builds release code
for each ABI, selects the matching APK and signs a private copy under
`build/local-phone` with the default Android development key. It requires the
release build setup and Android build tools 36.0.0. A signature mismatch stops
the update without removing the installed app.

The Dart console follows Flutter and crash messages from the app UID.
Use **ذكر و صدقة: Android logs (app only)** for full native logs. The compact
configuration has no hot reload or Flutter breakpoints. The Android development
script above still supports hot reload with `config/dev.json`, which installs a
larger debug build. Reopen the compact build to clear extracted JIT snapshots.
For the web choose **ذكر و صدقة — Web (Supabase Development)**.

Demo Mode stores content locally and is not an authentication or production
security boundary. Missing Supabase configuration now shows a startup error
instead of silently selecting the demo backend. Demo Mode remains available
when explicitly requested with `--dart-define=AZKAR_DEMO_MODE=true`. A release
app requires Supabase configuration and refuses to start in Demo Mode.

## Supabase configuration

Flutter reads compile-time definitions; it does not load `.env` files.
`config/dev.json` supplies the project URL, **anon/publishable** key, and
development authentication flags. Never put a service-role key in the client
or in a checked-in file.

```powershell
flutter run -d edge --dart-define-from-file=config/dev.json
```

With either Supabase value missing, normal app launches show a configuration
error and do not initialize authentication or fall back to local demo data.
Admin writes must be protected by Supabase Auth and database RLS policies.

## Personal pages and tenant setup

The unified `/login` screen authenticates both regular users and platform
administrators through the same Supabase Auth project. Admin access is resolved
from an active `admin_profiles` row; signup metadata and editable user metadata
never grant administrator access. The `/admin/login` path redirects to `/login`
for compatibility. Registration uses `/register` and asks only for a display name,
email, password, and password confirmation. Supabase Auth metadata supplies the
display name and generated Arabic page title; the database trigger creates the
profile and exactly one unpublished memorial page with a unique UUID-derived
slug. Slug creation stays in the database, and owners can later edit the title
and slug in dashboard page settings.

Check provisioning and account isolation in a separate environment before enabling registration. The registration flag is an operational guard. See
[`docs/MULTI_TENANT_SETUP.md`](MULTI_TENANT_SETUP.md) for the schema and
RLS boundaries. To enable signup in another build, use
`--dart-define=AZKAR_AUTH_SCHEMA_VERIFIED=true` only after independently
verifying that project's schema and RLS.

## Quran assets

`assets/data/quran_uthmani.json` is the authoritative text asset. To rebuild the
surah index and the homepage Bismillah from that same source:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build_quran_index.ps1
```

The index is derived metadata; do not edit or regenerate the Quranic text.
