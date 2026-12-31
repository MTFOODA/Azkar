import '../domain/tafsir_source.dart';

/// Reports source navigation separately from locally licensed commentary.
class ExternalTafsirRepository implements TafsirRepository {
  const ExternalTafsirRepository();

  @override
  Future<List<TafsirSource>> availableSources() async => [
    TafsirSource(
      id: 'ksu-electronic-mushaf',
      name: 'King Saud University Electronic Mushaf',
      edition: 'External reader; edition details are maintained by the source',
      language: 'Arabic',
      uri: Uri(scheme: 'https', host: 'quran.ksu.edu.sa'),
      coverage: 'Open the source website to select an ayah and Tafsir.',
      redistributionVerified: false,
    ),
  ];
}
