import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../quran/presentation/quran_page.dart';

/// Opens the Quran reader at the last locally saved surah and ayah.
class QuranContinueHomeCard extends ConsumerStatefulWidget {
  const QuranContinueHomeCard({super.key, this.showDetails = true});

  final bool showDetails;

  @override
  ConsumerState<QuranContinueHomeCard> createState() =>
      _QuranContinueHomeCardState();
}

class _QuranContinueHomeCardState extends ConsumerState<QuranContinueHomeCard> {
  late Future<(int, int)> _position;

  @override
  void initState() {
    super.initState();
    _position = ref.read(quranReadingStoreProvider).readPosition();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<(int, int)>(
    future: _position,
    builder: (context, snapshot) {
      final position = snapshot.data ?? (1, 1);
      return Card(
        child: ListTile(
          leading: const Icon(Icons.menu_book_rounded),
          title: const Text('القرآن الكريم'),
          subtitle: widget.showDetails
              ? Text(
                  snapshot.hasData
                      ? 'متابعة القراءة · السورة ${position.$1}، الآية ${position.$2}'
                      : 'تصفح السور واحفظ الآيات',
                )
              : null,
          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
          onTap: () =>
              context.push('/quran?surah=${position.$1}&ayah=${position.$2}'),
        ),
      );
    },
  );
}
