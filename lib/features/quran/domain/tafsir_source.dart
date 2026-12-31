/// Metadata for a Tafsir edition. No commentary text is bundled by this app.
class TafsirSource {
  const TafsirSource({
    required this.id,
    required this.name,
    required this.edition,
    required this.language,
    required this.uri,
    required this.coverage,
    required this.redistributionVerified,
  });

  final String id;
  final String name;
  final String edition;
  final String language;
  final Uri uri;
  final String coverage;
  final bool redistributionVerified;
}

/// Source-aware boundary for a future licensed offline edition.
abstract interface class TafsirRepository {
  Future<List<TafsirSource>> availableSources();
}
