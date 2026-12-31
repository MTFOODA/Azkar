# Religious Content Sources and Verification

Last checked: 2026-12-31

## Quran text

- **Provider / edition:** Tanzil Quran Text, Uthmani, Hafs; local JSON metadata names `quran-uthmani`, provider Al Quran Cloud (`https://api.alquran.cloud/v1/quran/quran-uthmani`), retrieval date 2026-10-29.
- **Official download and terms:** [Tanzil download page](https://tanzil.net/pub/download/index.php). It identifies release 1.1 (February 2021). Terms permit verbatim copying/distribution, prohibit changing text, and require attribution plus a link to Tanzil.
- **Local canonical dataset:** `assets/data/quran_uthmani.json`; SHA-256 `AC8F9EEA8488C85958E22B3C1A2E3ABE692661927E666E56191F7A51E4140582`; 1,485,037 bytes.
- **Local surah index:** `assets/data/quran_index.json`; SHA-256 `0456FCBFC50183296B016F75DC375C7F86BE4D99AAD7742C03A25C0066785220`; 11,311 bytes.
- **Existing integrity evidence:** `QuranDataset.fromJson` checks 114 surahs, metadata total 6,236, canonical surah order and each listed ayah sequence/count. `test/data_integrity_test.dart` loads the bundled data and checks totals and Bismillah mapping. This is structural validation, not yet a fresh byte-for-byte comparison with a second dataset.
- **Cross-check:** Not completed in this checkpoint. Do not state that the local bytes were freshly matched against a second source until a compatible trusted reference is compared.
- **Basmala:** Dataset embeds basmala in ayah 1 for surahs other than At-Tawbah and includes the An-Naml occurrence as part of its ayah text. Preserve the selected dataset exactly; verify display behavior during reader work.

## Tafsir Ibn Kathir

- Reference pages: [KSU Electronic Mushaf](https://quran.ksu.edu.sa/) and the King Saud University Tafsir reader.
- **Status:** KSU is exposed as an external reader through a source-aware interface. A complete locally available edition and its redistribution permission remain unverified. Do not bundle or claim full offline Tafsir integration.

## Prayer times

- [AlAdhan calculation methods API](https://api.aladhan.com/v1/methods) returned method `EGYPT`, ID 5, named “Egyptian General Authority of Survey” with Fajr 19.5° and Isha 17.5°.
- [Egyptian General Authority of Survey prayer times](https://www.esa.gov.eg/praytimes.aspx) identifies the authority's responsibility for calculating daily prayer times and exposes city/month schedules. Example displayed for Cairo on 2026-12-29: Fajr 05:17, sunrise 06:50, Dhuhr 11:57, Asr 14:45, Maghrib 17:04, Isha 18:27. This is a source availability check, not a comprehensive discrepancy analysis.
- Existing app defaults to AlAdhan method 5; local cached calendars and timezone logic already exist.

## Quran fonts

- [King Fahd Complex computer fonts](https://qurancomplex.gov.sa/fonts) lists multiple Arabic/Quran font families and versions, including Naskh v2.0 and smart-device fonts v0.01. The page content inspected did not establish the license terms of the particular bundled font asset, nor which local binary came from that source.
- **Status:** No new Quran font is selected or certified in this checkpoint. Verify specific binary provenance, license, shaping and diacritic rendering before claiming a verified Mushaf font.

## Hijri/Quran metadata

- Tanzil metadata documentation describes surah revelation order, Juz, Hizb and Mushaf page values. The metadata file's redistribution terms were not established in this checkpoint, so these fields were not copied into the app.
- Ramadan uses Hijri metadata already returned by the existing prayer-time provider. Those dates are calculated and do not establish local moon-sighting confirmation.

## Attribution and change control

Display Tanzil attribution and a working Tanzil link wherever canonical Quran text is shown. Never normalize or rewrite displayed Quran text. Search normalization may only be a separate derived index. Record any future retrieval date, exact version, source URL, license, and SHA-256 here before adding religious data.


## Offline catalogue, 2026-12-31

The picker combines 55 existing selections, the [HadeethEnc](https://hadeethenc.com/ar/home) and [Hisn al-Muslim](https://www.hisnmuslim.com/api/ar/) assets in `sources.json`, and the derived indexes in `assets/data/quick_content_library/catalog_sources.json`. The latter manifest contains exact input URLs, input SHA-256 values and SHA-256 values of the generated files. Fetch the six Arabic minified JSON files listed there into `build/ara-<key>.json` and run `python tool/build_catalog.py` to regenerate. The upstream is [Hadith API edition @1](https://github.com/fawazahmed0/hadith-api) under the repository's [Unlicense](https://github.com/fawazahmed0/hadith-api/blob/1/LICENSE). Check the hashes before replacing the bundled indexes. Do not silently accept a changed upstream edition.

| Collection | Indexed rows |
| --- | ---: |
| Bukhari | 7,254 |
| Muslim | 7,195 |
| Abu Dawud | 661 |
| Tirmidhi | 1,870 |
| Nasa'i | 3,590 |
| Ibn Majah | 1,643 |

Book and report numbers use the electronic edition. The two Sahih collections have no per-record grades in this data and retain that distinction. For the four Sunan, require a nonempty set of reported grades, all on the script's explicit positive list, retaining the lower grade when both occur. Skip introductory section zero, missing texts, markup, replacement characters, and entries outside the app's text bounds. The index does not establish scholarly consensus, independent authentication, completeness, or uniqueness across books.

There are 25,750 hadith rows including the existing collection, 246 dhikr selections, 250 supplication selections and 19 tasbeeh selections. Cross-listings retain the original text. The 65 Quran supplications use full unmodified verses of the bundled [Tanzil](https://tanzil.net/) dataset. The five Quran shortcuts are separate from the full 114-surah range selector. Optional counter phrases are keyed to the source record in Hisn al-Muslim. Repetition preferences are personal goals.


## In-app Tafsir reader · 1.1.0

The reader requests individual verses from [Tafsir API](https://github.com/spa5k/tafsir_api/tree/3dc9adbd08e899343a55ae1883fb32dc6fa2e480) through jsDelivr using the Arabic editions `ar-tafseer-al-saddi` and `ar-tafsir-ibn-kathir`. Requests contain only the source, surah and verse numbers. The app checks the returned identifiers, caps response size and renders plain text. Commentary is retained in a bounded in-memory cache and is not bundled for redistribution. The King Saud University link remains available for comparison.
