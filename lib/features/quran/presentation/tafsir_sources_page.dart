import '../data/verse_tafsir.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/design/companion.dart';
import '../data/quran_dataset_repository.dart';
import '../domain/quran_dataset.dart';

/// عرض الشرح المطلوب داخل التطبيق مع الإبقاء على رابط مرجعي مستقل.
class TafsirLinks extends StatefulWidget {
  const TafsirLinks(this.surah, this.ayah, {super.key});
  final int surah, ayah;
  @override
  State<TafsirLinks> createState() => _LinksState();
}

class _LinksState extends State<TafsirLinks> {
  String book = 'saadi';
  static final repository = VerseTafsir();
  late Future<String> content = repository.read(
    book,
    widget.surah,
    widget.ayah,
  );
  int limit = 1100;
  void _load() {
    limit = 1100;
    content = repository.read(book, widget.surah, widget.ayah);
  }

  @override
  void didUpdateWidget(covariant TafsirLinks oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.surah != oldWidget.surah || widget.ayah != oldWidget.ayah) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DropdownButtonFormField<String>(
        initialValue: book,
        decoration: const InputDecoration(labelText: 'مصدر التفسير'),
        items: const [
          DropdownMenuItem(value: 'katheer', child: Text('تفسير ابن كثير')),
          DropdownMenuItem(value: 'saadi', child: Text('تفسير السعدي')),
        ],
        onChanged: (choice) {
          if (choice != null && choice != book) {
            setState(() {
              book = choice;
              _load();
            });
          }
        },
      ),
      const SizedBox(height: 12),
      FutureBuilder<String>(
        future: content,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Semantics(
              label: 'تحميل التفسير',
              child: const LinearProgressIndicator(),
            );
          }
          if (snapshot.hasError) {
            return Column(
              children: [
                const Text(
                  'تعذّر تحميل التفسير. تأكد من الاتصال بالإنترنت أو اختر التفسير الآخر.',
                ),
                TextButton.icon(
                  onPressed: () => setState(_load),
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة المحاولة'),
                ),
              ],
            );
          }
          final text = snapshot.requireData;
          final space = text.indexOf(' ', limit.clamp(0, text.length));
          final end = space < 0 ? text.length : space;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SelectableText(
                text.substring(0, end),
                textDirection: TextDirection.rtl,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(height: 1.9),
              ),
              if (end < text.length)
                TextButton.icon(
                  icon: const Icon(Icons.expand_more),
                  label: const Text('متابعة قراءة التفسير'),
                  onPressed: () => setState(() => limit = end + 2500),
                ),
              const SizedBox(height: 8),
              Text(
                'المصدر • ${book == 'saadi' ? 'السعدي' : 'ابن كثير'} · Tafsir API',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: () async {
          try {
            if (await launchUrl(
              Uri.https(
                'quran.ksu.edu.sa',
                '/tafseer/$book/sura${widget.surah}-aya${widget.ayah}.html',
              ),
              mode: LaunchMode.externalApplication,
            )) {
              return;
            }
          } on Exception catch (_) {
            /* Report a failed browser handoff below. */
          }
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('تعذّر فتح المصدر.')));
          }
        },
        icon: const Icon(Icons.open_in_new),
        label: const Text('قراءة التفسير بموقع جامعة الملك سعود'),
      ),
    ],
  );
}

class TafsirSourcesPage extends StatefulWidget {
  const TafsirSourcesPage({super.key, this.surah = 1, this.ayah = 1});
  final int surah, ayah;
  @override
  State<TafsirSourcesPage> createState() => _SourcesState();
}

class _SourcesState extends State<TafsirSourcesPage> {
  final dataset = QuranDatasetRepository().dataset();
  late int surah = widget.surah.clamp(1, 114), ayah = widget.ayah;
  @override
  Widget build(BuildContext context) => FutureBuilder<QuranDataset>(
    future: dataset,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(child: Text('تعذر تحميل المصحف.'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = snapshot.requireData;
      final count = data.surah(surah)!.ayahCount;
      final verse = ayah.clamp(1, count);
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const CompanionHeading(
                'تفسير القرآن',
                'اختر السورة والآية لقراءة التفسير هنا.',
                Icons.library_books_outlined,
              ),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: surah,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'السورة'),
                      items: [
                        for (final s in data.surahs)
                          DropdownMenuItem(
                            value: s.number,
                            child: Text(Companion.digits(s.labelAr)),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            surah = v;
                            ayah = 1;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      key: ValueKey(surah),
                      initialValue: verse,
                      decoration: const InputDecoration(labelText: 'الآية'),
                      items: [
                        for (var i = 1; i <= count; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(Companion.digits('$i من $count')),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => ayah = v);
                      },
                    ),
                    const SizedBox(height: 18),
                    Panel(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: SelectableText(
                        data.verseBody(surah, verse)!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 29,
                          height: 2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    TafsirLinks(surah, verse),
                    TextButton.icon(
                      onPressed: () =>
                          context.go('/quran?surah=$surah&ayah=$verse'),
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('العودة للمصحف'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
