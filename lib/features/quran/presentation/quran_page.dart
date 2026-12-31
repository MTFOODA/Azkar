import 'package:azkar/core/utils/user_input.dart';

import '../../home/presentation/home_daily_worship_section.dart';
import '../../home_widget/data/widget_snapshot_refresh.dart';
import '../../worship/data/daily_worship_store.dart';
import 'mushaf_paragraph.dart';
import 'tafsir_sources_page.dart';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/design/companion.dart';

import 'package:flutter/rendering.dart'
    show RenderParagraph, RenderAbstractViewport;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/app_palette.dart';
import '../data/quran_dataset_repository.dart';
import '../data/quran_reading_store.dart';
import '../domain/quran_dataset.dart';

final quranReadingStoreProvider = Provider<QuranReadingStore>(
  (ref) => QuranReadingStore(),
);

/// Arabic documentation: فهرس القرآن والقارئ النصي دون اتصال بالشبكة.
class QuranPage extends ConsumerStatefulWidget {
  const QuranPage({super.key, this.initialSurah, this.initialAyah});

  final int? initialSurah;
  final int? initialAyah;

  @override
  ConsumerState<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends ConsumerState<QuranPage> {
  final _search = TextEditingController();
  QuranDataset? _dataset;
  List<QuranSurahMeta> _surahs = const [];
  (int, int) _position = (1, 1);
  Set<String> _bookmarks = {};
  final _paragraph = GlobalKey();

  final _scroll = ScrollController();
  final _taps = <int, TapGestureRecognizer>{};
  int? _selectedSurah;
  double _fontScale = 1;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Arabic documentation: يحمّل البيانات المحلية والموضع المحفوظ.
  Future<void> _load() async {
    final repository = QuranDatasetRepository();
    final store = ref.read(quranReadingStoreProvider);
    final values = await Future.wait<Object>([
      repository.dataset(),
      repository.surahIndex(),
      store.readPosition(),
      store.readBookmarks(),
      store.readFontScale(),
    ]);
    if (!mounted) return;
    final dataset = values[0] as QuranDataset;
    final pos = values[2] as (int, int);
    final requested = widget.initialSurah ?? pos.$1;
    final start = dataset.surah(requested);
    final first =
        (widget.initialAyah ?? (widget.initialSurah == null ? pos.$2 : 1))
            .clamp(1, start?.ayahCount ?? 1)
            .toInt();
    setState(() {
      _dataset = values[0] as QuranDataset;
      _surahs = values[1] as List<QuranSurahMeta>;
      _position = start == null ? pos : (start.number, first);
      _bookmarks = (values[3] as List<(int, int)>)
          .map((value) => '${value.$1}:${value.$2}')
          .toSet();
      // Legacy sizes such as 75% and 105% must not shift the entire scale.
      _fontScale = ((values[4] as double) * 10).round().clamp(8, 15) / 10;
      _selectedSurah = start?.number;

      _loading = false;
    });
    if (start != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAyah(first);
      });
    }
  }

  void _open(int surah, [int? target]) {
    setState(() => _selectedSurah = surah);
    final ayah = target ?? (surah == _position.$1 ? _position.$2 : 1);

    _save(surah, ayah);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showAyah(ayah));
  }

  /// Arabic documentation: ينقل العرض إلى الآية المحفوظة بعد بناء القائمة.
  void _showAyah(int ayah) {
    if (!mounted || !_scroll.hasClients) return;
    if (ayah == 1) {
      _scroll.jumpTo(0);
      return;
    }
    final p = _paragraph.currentContext?.findRenderObject();
    if (p is! RenderParagraph || !p.hasSize) return;
    final surah = _selectedSurah!;
    var start = 0;
    for (var i = 1; i < ayah; i++) {
      start += _dataset!.verseBody(surah, i)!.length + _markerText(i).length;
    }
    final boxes = p.getBoxesForSelection(
      TextSelection(
        baseOffset: start,
        extentOffset: start + _dataset!.verseBody(surah, ayah)!.length,
      ),
    );
    if (boxes.isEmpty) return;
    final pos = _scroll.position;
    final y = boxes.first.top;
    final offset = RenderAbstractViewport.of(p)
        .getOffsetToReveal(p, .08, rect: Rect.fromLTWH(0, y, p.size.width, 1))
        .offset;
    pos.jumpTo(offset.clamp(pos.minScrollExtent, pos.maxScrollExtent));
  }

  /// نحدّد الآية بالموضع الفعلي للحرف بعد التفاف السطور وتكبير الخط.
  void _at(LongPressStartDetails details, int surah, int to) {
    final p = _paragraph.currentContext?.findRenderObject();
    if (p is! RenderParagraph) return;
    final offset = p
        .getPositionForOffset(p.globalToLocal(details.globalPosition))
        .offset;
    var n = 0;
    for (var i = 1; i <= to; i++) {
      n += _dataset!.verseBody(surah, i)!.length + _markerText(i).length;
      if (offset < n) {
        _verseSheet(surah, i);
        return;
      }
    }
  }

  /// يحمّل التفسير داخل نافذة الآية عند الطلب.
  Future<void> _verseSheet(int s, int a) async {
    final body = _dataset!.verseBody(s, a)!;
    final title = '${_dataset!.surah(s)!.name} · الآية ${Companion.digits(a)}';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title, style: Theme.of(ctx).textTheme.labelLarge),
                ),
                const CloseButton(),
              ],
            ),
            Text('تفسير الآية', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 16),
            Panel(
              color: Theme.of(ctx).colorScheme.secondaryContainer,
              child: SelectableText(
                body,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 24,
                  height: 1.9,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TafsirLinks(s, a),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.push('/quran/tafsir?surah=$s&ayah=$a');
                  },
                  icon: const Icon(Icons.library_books_outlined),
                  label: const Text('صفحة التفسير'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    _save(s, a);
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.bookmark_added_outlined),
                  label: const Text('حفظ الموضع'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: body));
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('نسخ'),
                ),
                OutlinedButton.icon(
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(text: '$body\n$title'),
                  ),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('مشاركة'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(int surah, int ayah) async {
    setState(() => _position = (surah, ayah));
    await ref.read(quranReadingStoreProvider).savePosition(surah, ayah);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_dataset == null) {
      return const Center(child: Text('تعذّر تحميل القرآن دون اتصال.'));
    }
    if (_selectedSurah != null) return _reader(theme, _selectedSurah!);

    final query = _search.text.trim().toLowerCase();
    final matches = _surahs
        .where(
          (surah) =>
              query.isEmpty ||
              surah.name.toLowerCase().contains(query) ||
              surah.englishName.toLowerCase().contains(query) ||
              '${surah.number}'.contains(query),
        )
        .toList();
    final ayahMatches = query.length < 2
        ? const <(int, int)>[]
        : _dataset!.searchAyahs(query);
    return ListView(
      padding: const EdgeInsets.all(AppPalette.spaceMd),
      children: [
        const CompanionHeading(
          'القرآن الكريم',
          'المصحف الشريف',
          Icons.menu_book_outlined,
        ),
        const SizedBox(height: 8),
        Text(
          'نص عثماني كامل متاح دون اتصال • ١١٤ سورة',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.menu_book_rounded),
            title: const Text('متابعة القراءة'),
            subtitle: Text('السورة ${_position.$1} • الآية ${_position.$2}'),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            onTap: () => _open(_position.$1),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.bookmark_outline),
            title: const Text('الإشارات المرجعية'),
            subtitle: Text('${_bookmarks.length} آية محفوظة'),
            onTap: _openBookmarks,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text('ورد القرآن بعد الصلاة'),
            subtitle: const Text('متابعة قراءة اختيارية بموضع مستقل'),
            onTap: () => context.push('/quran/program'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('مصادر التفسير'),
            subtitle: const Text('اقرأ تفسير السعدي أو ابن كثير داخل التطبيق'),
            onTap: () => context.push('/quran/tafsir'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          inputFormatters: UserInput.searchFormatters,
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'ابحث عن سورة',
          ),
        ),
        const SizedBox(height: 8),
        for (final surah in matches)
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${surah.number}')),
              title: Text(surah.name, textDirection: TextDirection.rtl),
              subtitle: Text('${surah.englishName} • ${surah.ayahCount} آية'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(surah.number),
            ),
          ),
        if (ayahMatches.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('نتائج من الآيات', style: theme.textTheme.titleMedium),
          for (final match in ayahMatches)
            Card(
              child: ListTile(
                title: Text(
                  _surahs[match.$1 - 1].name,
                  textDirection: TextDirection.rtl,
                ),
                subtitle: Text(
                  'الآية ${match.$2} • ${_dataset!.verseBody(match.$1, match.$2)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  _open(match.$1, match.$2);
                },
              ),
            ),
        ],
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () => context.push('/sources'),
          icon: const Icon(Icons.info_outline),
          label: const Text('المصدر: مشروع تنزيل — Tanzil.net'),
        ),
      ],
    );
  }

  Widget _reader(ThemeData theme, int surahNumber) {
    final surah = _dataset!.surah(surahNumber)!;
    final opening = _dataset!.openingBasmala(surahNumber);
    final style = theme.textTheme.headlineSmall!.copyWith(
      fontSize: 29 * _fontScale,
      height: 1.95,
      fontWeight: FontWeight.normal,
      letterSpacing: 0,
      wordSpacing: 0,
      fontFamily: 'Amiri',
    );
    final c = theme.colorScheme;
    final paper = theme.brightness == Brightness.light
        ? const Color(0xfffff8e9)
        : const Color(0xff242d24);
    final passage = GestureDetector(
      onLongPressStart: (d) => _at(d, surahNumber, surah.ayahCount),
      child: MushafParagraph(
        spans: [
          for (var ayah = 1; ayah <= surah.ayahCount; ayah++) ...[
            TextSpan(
              text: _dataset!.verseBody(surahNumber, ayah)!,
              recognizer: _taps.putIfAbsent(ayah, TapGestureRecognizer.new)
                ..onTap = () => _save(surahNumber, ayah),
              style: TextStyle(
                backgroundColor: ayah == _position.$2
                    ? theme.colorScheme.primary.withValues(alpha: .07)
                    : null,
              ),
            ),
            _marker(theme, surahNumber, ayah),
          ],
        ],
        paragraphKey: _paragraph,
        style: style,
      ),
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'القرآن الكريم',
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              TextButton.icon(
                onPressed: _openBookmarks,
                icon: const Icon(Icons.bookmarks_outlined),
                label: const Text('الإشارات'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: Panel(
            padding: 8,
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, box) {
                    final compact =
                        box.maxWidth < 317 ||
                        MediaQuery.textScalerOf(context).scale(16) > 19;
                    final title = InkWell(
                      onTap: () => setState(() => _selectedSurah = null),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(surah.name, style: theme.textTheme.titleMedium),
                          Text(
                            Companion.digits(
                              '${_position.$2} من ${surah.ayahCount} آية',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    );
                    final tools = <Widget>[
                      IconButton(
                        tooltip: 'Increase Quran text size',
                        onPressed: _fontScale >= 1.5
                            ? null
                            : () => _changeFont(1),
                        icon: const Icon(Icons.add),
                      ),
                      Text('${(_fontScale * 100).round()}%'),
                      IconButton(
                        tooltip: 'Decrease Quran text size',
                        onPressed: _fontScale <= .8
                            ? null
                            : () => _changeFont(-1),
                        icon: const Icon(Icons.remove),
                      ),
                      IconButton(
                        tooltip: 'فهرس السور والبحث',
                        onPressed: () => setState(() => _selectedSurah = null),
                        icon: const Icon(Icons.tune_rounded),
                      ),
                      IconButton(
                        tooltip: 'تفسير الآية',
                        onPressed: () => _verseSheet(surahNumber, _position.$2),
                        icon: const Icon(Icons.menu_book_outlined),
                      ),
                    ];
                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          title,
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            alignment: WrapAlignment.spaceBetween,
                            children: tools,
                          ),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: title),
                        ...tools,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: _position.$2 / surah.ayahCount,
                  borderRadius: BorderRadius.circular(10),
                ),
              ],
            ),
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            key: ValueKey(surahNumber),
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 36),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: c.secondary.withValues(alpha: .4)),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: c.secondary.withValues(alpha: .3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          IconButton.filledTonal(
                            tooltip: 'السورة السابقة',
                            onPressed: surahNumber == 1
                                ? null
                                : () => _open(surahNumber - 1, 1),
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                          Expanded(
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),

                                decoration: BoxDecoration(
                                  color: c.secondaryContainer,
                                  borderRadius: BorderRadius.circular(45),
                                  border: Border.all(
                                    color: c.secondary.withValues(alpha: .5),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.auto_awesome_outlined,
                                      size: 14,
                                      color: c.secondary,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        surah.name,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 21,
                                          fontFamily: 'Amiri',
                                          color: c.secondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.auto_awesome_outlined,
                                      size: 14,
                                      color: c.secondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          IconButton.filledTonal(
                            tooltip: 'السورة التالية',
                            onPressed: surahNumber == 114
                                ? null
                                : () => _open(surahNumber + 1, 1),
                            icon: const Icon(
                              Icons.chevron_left_rounded,
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (opening != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          opening,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.center,
                          style: style.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    passage,
                    if (surahNumber == 18 &&
                        DateTime.now().weekday == DateTime.friday)
                      const _KahfCompletion(),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: surahNumber <= 1
                              ? null
                              : () => _open(surahNumber - 1, 1),
                          child: const Text('السورة السابقة'),
                        ),
                        TextButton(
                          onPressed: surahNumber >= 114
                              ? null
                              : () => _open(surahNumber + 1, 1),
                          child: const Text('السورة التالية'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// تُكتب علامة الآية داخل الفقرة نفسها ليتبع رقمها موضعه الصحيح في اتجاه القراءة.
  String _markerText(int ayah) {
    final n = ayah
        .toString()
        .split('')
        .map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)])
        .join();
    return '\u202f\u200f﴿$n﴾\u200f ';
  }

  /// الضغط على الرقم يحفظ الآية، والضغط على نصها يحفظ موضع القراءة.
  TextSpan _marker(ThemeData theme, int surah, int ayah) {
    final id = '$surah:$ayah';
    final saved = _bookmarks.contains(id);
    final action = saved ? 'إزالة الإشارة' : 'حفظ الآية';
    return TextSpan(
      text: _markerText(ayah),
      semanticsLabel: ' $action $ayah ',
      style: TextStyle(
        fontSize: 20 * _fontScale,
        color: saved
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.secondary,
        backgroundColor: saved ? theme.colorScheme.primary : null,
      ),
      recognizer: _taps.putIfAbsent(-ayah, TapGestureRecognizer.new)
        ..onTap = () async {
          final result = await ref
              .read(quranReadingStoreProvider)
              .toggleBookmark(surah, ayah);
          if (!mounted) return;
          setState(() {
            if (result) {
              _bookmarks.add(id);
            } else {
              _bookmarks.remove(id);
            }
          });
        },
    );
  }

  Future<void> _openBookmarks() async {
    final store = ref.read(quranReadingStoreProvider);
    await context.push('/quran/bookmarks');
    if (!mounted) return;
    final updated = await store.readBookmarks();
    if (mounted) {
      setState(
        () => _bookmarks = updated.map((e) => '${e.$1}:${e.$2}').toSet(),
      );
    }
  }

  Future<void> _changeFont(int steps) async {
    final next = ((_fontScale * 10).round() + steps).clamp(8, 15) / 10;
    setState(() => _fontScale = next);
    if (_position.$2 > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAyah(_position.$2);
      });
    }
    await ref.read(quranReadingStoreProvider).saveFontScale(next);
  }
}

/// Reaching the last line alone must never complete Friday's reading.
class _KahfCompletion extends ConsumerStatefulWidget {
  const _KahfCompletion();

  @override
  ConsumerState<_KahfCompletion> createState() => _KahfCompletionState();
}

class _KahfCompletionState extends ConsumerState<_KahfCompletion> {
  final store = DailyWorshipStore();
  bool? complete;
  @override
  void initState() {
    super.initState();
    store.readDay(DateTime.now()).then((goals) {
      if (mounted) {
        setState(() => complete = goals['kahf_quran']?['completed'] == true);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: FilledButton.tonalIcon(
      icon: Icon(
        complete == true ? Icons.check_circle : Icons.check_circle_outline,
      ),
      label: Text(
        complete == true ? 'تم تسجيل قراءة الكهف' : 'أتممت قراءة سورة الكهف',
      ),
      onPressed: complete != false
          ? null
          : () async {
              final now = DateTime.now();
              if (now.weekday != DateTime.friday) return;
              await store.setCompleted(now, 'kahf_quran', true);
              if (!mounted) return;
              setState(() => complete = true);
              ref.invalidate(worshipRefreshProvider);
              await ref.read(widgetSnapshotRefreshProvider).refresh('worship');
            },
    ),
  );
}
