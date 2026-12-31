import '../../../core/utils/youtube_url.dart';

import 'package:azkar/core/utils/user_input.dart';

import '../../../core/utils/app_exception.dart';
import '../../quran/data/quran_dataset_repository.dart';
import '../domain/content_item.dart';
import '../domain/content_type.dart';
import 'quick_content_library.dart';

/// Shared by the local and remote writers, regardless of the editor's role.
/// Existing rows remain available for presentation-only changes.
abstract final class ReligiousContentPolicy {
  static const dedications = [
    'صدقة جارية',
    'صدقة جارية على روح والدي',
    'صدقة جارية على روح والدتي',
    'صدقة جارية عن والدَيّ',
    'صدقة جارية عن أحبتنا',
    'نسألكم الدعاء بالرحمة والمغفرة',
    'شاركوا الصفحة واذكروا أحبتنا في دعائكم',
    'اللهم اغفر له وارحمه',
    'اللهم اغفر لها وارحمها',
    'اللهم اغفر لهم وارحمهم',
  ];

  static String _text(String? text) => text?.trim() ?? '';
  static bool _sameBody(ContentItem a, ContentItem b) =>
      a.arabicText == b.arabicText &&
      _text(a.source) == _text(b.source) &&
      _text(a.description) == _text(b.description) &&
      _text(a.narrator) == _text(b.narrator) &&
      _text(a.hadithNumber) == _text(b.hadithNumber) &&
      a.authenticity == b.authenticity &&
      _text(a.explanation) == _text(b.explanation) &&
      _text(a.translation) == _text(b.translation);

  static Never _reject() => throw const ValidationException({
    'arabicText': 'اختر النص ومصدره من المكتبة.',
  }, messageAr: 'اختر النص ومصدره من المكتبة.');

  static Future<void> verify(ContentItem item, {ContentItem? previous}) async {
    if (item.type == ContentType.youtube) {
      if (!YoutubeUrl.isValid(item.videoUrl ?? '')) _reject();
      return;
    }
    if (item.type == ContentType.dedication) {
      UserInput.requireValid(UserInput.nameError(item.personName));
    }
    if (item.type == ContentType.dedication &&
        _text(item.dedicationMessage).isNotEmpty &&
        item.dedicationMessage != previous?.dedicationMessage &&
        !dedications.contains(item.dedicationMessage)) {
      _reject();
    }
    if (previous != null &&
        item.title == previous.title &&
        _sameBody(item, previous) &&
        item.surahNumber == previous.surahNumber &&
        item.ayahFrom == previous.ayahFrom &&
        item.ayahTo == previous.ayahTo &&
        _text(item.surahName) == _text(previous.surahName)) {
      return;
    }
    final title = item.title.replaceFirst(RegExp(r'( \(نسخة\))+$'), '').trim();
    if (item.type == ContentType.quran) {
      final dataset = await QuranDatasetRepository().dataset();
      final s = item.surahNumber ?? 0;
      final from = item.ayahFrom ?? 0;
      final to = item.ayahTo ?? from;
      final name = dataset.surah(s)?.name;
      if (name == null ||
          name != item.surahName ||
          dataset.rangeText(s, from, to) != item.arabicText ||
          _text(item.translation).isNotEmpty ||
          _text(item.description).isNotEmpty ||
          item.source != 'القرآن الكريم — $name') {
        _reject();
      }
      if (title == '$name • $from–$to') return;
      final options = await QuickContentLibrary.forType(ContentType.quran);
      if (options.any(
        (p) =>
            p.title == title &&
            p.data['surah'] == s &&
            p.data['from'] == from &&
            p.data['to'] == to,
      )) {
        return;
      }
      _reject();
    }
    final dedication = item.type == ContentType.dedication;
    if (dedication &&
        item.arabicText.isEmpty &&
        title.isEmpty &&
        _text(item.description).isEmpty) {
      return;
    }
    bool matches(QuickContentPreset p) {
      if (p.data['text'] != item.arabicText) return false;
      if (dedication) {
        return item.source == p.source &&
            title.isEmpty &&
            _text(item.description).isEmpty;
      }
      return title == p.title.trim() && _sameBody(item, p.createDraft());
    }

    final options = await QuickContentLibrary.forType(
      dedication ? ContentType.dua : item.type,
    );
    if (options.any(matches)) return;
    if (item.type == ContentType.hadith) {
      for (final book in QuickContentLibrary.hadithBooks.entries) {
        if (book.value == item.source &&
            (await QuickContentLibrary.book(book.key)).any(matches)) {
          return;
        }
      }
    }
    _reject();
  }
}
