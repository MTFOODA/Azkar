import 'package:azkar/core/utils/user_input.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/arabic_text_utils.dart';
import '../data/quick_content_library.dart';
import '../domain/content_type.dart';

class QuickContentPicker extends StatefulWidget {
  const QuickContentPicker({
    super.key,
    required this.type,
    this.browse = false,
    this.maxLength,
  });
  final ContentType type;
  final bool browse;
  final int? maxLength;
  @override
  State<QuickContentPicker> createState() => _QuickContentPickerState();
}

class _QuickContentPickerState extends State<QuickContentPicker> {
  late Future<List<QuickContentPreset>> _loader;
  String _search = '';
  String? _category;
  String _book = '';
  void _changeEdition(String key) {
    setState(() {
      _book = key;
      _search = '';
      _category = null;
      _loader = key.isEmpty
          ? QuickContentLibrary.forType(widget.type)
          : QuickContentLibrary.book(key);
    });
  }

  @override
  void initState() {
    super.initState();
    _loader = QuickContentLibrary.forType(widget.type);
  }

  @override
  void didUpdateWidget(covariant QuickContentPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type) {
      _book = '';
      _loader = QuickContentLibrary.forType(widget.type);
      _search = '';
      _category = null;
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      minChildSize: 0.75,
      builder: (context, controller) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: SizedBox(
            height: constraints.maxHeight.clamp(420.0, double.infinity),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.browse
                              ? widget.type.pluralLabelAr
                              : 'اختيارات سريعة — ${widget.type.pluralLabelAr}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (widget.type == ContentType.hadith)
                    DropdownButtonFormField<String>(
                      initialValue: _book,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'المجموعة',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('الموسوعة والمختارات'),
                        ),
                        for (final entry
                            in QuickContentLibrary.hadithBooks.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (key) {
                        if (key != null) _changeEdition(key);
                      },
                    ),
                  TextField(
                    inputFormatters: UserInput.searchFormatters,
                    key: ValueKey(
                      'quick-content-search-${widget.type.id}$_book',
                    ),
                    decoration: const InputDecoration(
                      labelText: 'ابحث عن نص أو عنوان',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) => setState(
                      () => _search = ArabicTextUtils.comparisonKey(value),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<QuickContentPreset>>(
                      key: ValueKey((widget.type, _book)),
                      future: _loader,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const Center(
                            child: Text(
                              'تعذّر تحميل المكتبة. أعد فتحها للمحاولة مجددًا.',
                            ),
                          );
                        }
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final categories =
                            snapshot.data!
                                .expand((item) => item.categories)
                                .toSet()
                                .toList()
                              ..sort();
                        final items = snapshot.data!
                            .where(
                              (item) =>
                                  item.type == widget.type &&
                                  (widget.maxLength == null ||
                                      (item.data['text'] as String).length <=
                                          widget.maxLength!) &&
                                  (_category == null ||
                                      item.categories.contains(_category)) &&
                                  (_search.isEmpty ||
                                      item.normalizedSearchText.contains(
                                        _search,
                                      )),
                            )
                            .toList();
                        final list = items.isEmpty
                            ? const Center(
                                child: Text(
                                  'لا توجد نتائج. جرّب كلمة أخرى أو غيّر الباب.',
                                ),
                              )
                            : ListView.separated(
                                controller: controller,
                                itemCount: items.length,
                                separatorBuilder: (_, index) => const Divider(),
                                itemBuilder: (context, index) {
                                  final item = items[index];
                                  return ListTile(
                                    key: ValueKey(
                                      'quick-preset-${item.type.id}-${item.id}',
                                    ),
                                    title: Text(
                                      item.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      item.hadithBookEntry
                                          ? item.data['text'] as String
                                          : item.reference,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: Icon(
                                      widget.browse
                                          ? Icons.menu_book
                                          : Icons.add_circle_outline,
                                    ),
                                    onTap: () {
                                      if (!widget.browse) {
                                        Navigator.pop(context, item);
                                        return;
                                      }
                                      showDialog<void>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          scrollable: true,
                                          title: Text(
                                            item.reference,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          content: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              SelectableText(
                                                item.data['text'] as String,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleLarge
                                                    ?.copyWith(height: 1.85),
                                              ),
                                              if (item.id.startsWith(
                                                'dua-ayah-',
                                              ))
                                                TextButton.icon(
                                                  onPressed: () => launchUrl(
                                                    Uri.parse(
                                                      'https://tanzil.net/',
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.open_in_new,
                                                  ),
                                                  label: const Text(
                                                    'النص العثماني • تنزيل',
                                                  ),
                                                ),
                                              if (item.hadithBookEntry)
                                                const Text(
                                                  'الرقم حسب فهرس Hadith API',
                                                ),
                                              if (item.data['excerpt'] == true)
                                                const Text('مقتطف من الحديث'),
                                            ],
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text('رجوع'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  );
                                },
                              );
                        return Column(
                          children: [
                            if (categories.length > 1) ...[
                              DropdownButtonFormField<String>(
                                key: ValueKey(
                                  'quick-content-category-${widget.type.id}',
                                ),
                                initialValue: _category ?? '',
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'الباب',
                                ),
                                items: [
                                  const DropdownMenuItem(
                                    value: '',
                                    child: Text('كل الأبواب'),
                                  ),
                                  for (final category in categories)
                                    DropdownMenuItem(
                                      value: category,
                                      child: Text(
                                        category,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (value) => setState(
                                  () => _category = value == '' ? null : value,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                '${items.length} اختيار متاح',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Expanded(child: list),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> showReligiousLibrary(BuildContext context) async {
  final type = await showModalBottomSheet<ContentType>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      children: [
        for (final item in const {
          ContentType.hadith: Icons.library_books_outlined,
          ContentType.azkar: Icons.wb_sunny_outlined,
          ContentType.dua: Icons.volunteer_activism_outlined,
          ContentType.tasbeeh: Icons.touch_app_outlined,
        }.entries)
          ListTile(
            leading: Icon(item.value),
            title: Text(item.key.pluralLabelAr),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.pop(ctx, item.key),
          ),
      ],
    ),
  );
  if (type == null || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => QuickContentPicker(type: type, browse: true),
  );
}
