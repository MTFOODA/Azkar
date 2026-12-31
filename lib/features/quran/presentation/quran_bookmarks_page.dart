import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/app_palette.dart';
import '../data/quran_dataset_repository.dart';
import '../domain/quran_dataset.dart';
import 'quran_page.dart';

/// Arabic documentation: صفحة مستقلة لإدارة الآيات المحفوظة.
class QuranBookmarksPage extends ConsumerStatefulWidget {
  const QuranBookmarksPage({super.key});

  @override
  ConsumerState<QuranBookmarksPage> createState() => _QuranBookmarksPageState();
}

class _QuranBookmarksPageState extends ConsumerState<QuranBookmarksPage> {
  late Future<(List<QuranSurahMeta>, List<(int, int)>)> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<(List<QuranSurahMeta>, List<(int, int)>)> _load() async {
    final values = await Future.wait<Object>([
      QuranDatasetRepository().surahIndex(),
      ref.read(quranReadingStoreProvider).readBookmarks(),
    ]);
    return (values[0] as List<QuranSurahMeta>, values[1] as List<(int, int)>);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FutureBuilder<(List<QuranSurahMeta>, List<(int, int)>)>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (surahs, bookmarks) = snapshot.data!;
        if (bookmarks.isEmpty) {
          return const Center(child: Text('لا توجد آيات محفوظة بعد'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(AppPalette.spaceMd),
          itemCount: bookmarks.length,
          itemBuilder: (context, index) {
            final (surah, ayah) = bookmarks[index];
            return Card(
              child: ListTile(
                title: Text(
                  surahs[surah - 1].name,
                  textDirection: TextDirection.rtl,
                ),
                subtitle: Text('الآية $ayah'),
                trailing: IconButton(
                  tooltip: 'إزالة الإشارة',
                  icon: const Icon(Icons.bookmark_remove_outlined),
                  onPressed: () async {
                    await ref
                        .read(quranReadingStoreProvider)
                        .toggleBookmark(surah, ayah);
                    if (!mounted) return;
                    // ابدأ القراءة قبل تحديث الحالة.
                    final next = _load();
                    setState(() {
                      _future = next;
                    });
                  },
                ),
                onTap: () => context.push('/quran?surah=$surah&ayah=$ayah'),
              ),
            );
          },
        );
      },
    ),
  );
}
