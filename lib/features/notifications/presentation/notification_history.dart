import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/notification_history_store.dart';

typedef _Event = (DateTime, String);

class NotificationHistory extends StatefulWidget {
  const NotificationHistory({super.key, required this.userId});
  final String userId;
  @override
  State<NotificationHistory> createState() => _HistoryState();
}

class _HistoryState extends State<NotificationHistory> {
  late Future<List<_Event>> rows = _load();
  bool onlyNew = false;
  Set<String> reviewed = {};
  String _id(_Event e) => '${e.$1.millisecondsSinceEpoch}|${e.$2}';

  Future<List<_Event>> _load() async {
    final user = widget.userId;
    final data = await NotificationHistoryStore.read(user);
    final saved = await NotificationHistoryStore.reviewed(user);
    if (mounted && user == widget.userId) {
      reviewed = data.map(_id).where(saved.contains).toSet();
    }
    return data;
  }

  void _review(Iterable<_Event> events, {bool remove = false}) {
    setState(() {
      if (remove) {
        reviewed.removeAll(events.map(_id));
      } else {
        reviewed.addAll(events.map(_id));
      }
    });
    NotificationHistoryStore.setReviewed(widget.userId, reviewed);
  }

  String? filter;
  static const labels = {
    'prayer': 'مواقيت الصلاة',
    'tasbeeh': 'التسبيح',
    'quran': 'القرآن',
    'azkar': 'الأذكار',
    'kahf': 'سورة الكهف',
    'other': 'تذكير',
  };
  @override
  void didUpdateWidget(NotificationHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId) {
      filter = null;
      onlyNew = false;
      rows = _load();
    }
  }

  List<Widget> groups(List<_Event> items, int level) {
    if (level == 4) {
      return [
        for (final entry in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Checkbox(
              value: reviewed.contains(_id(entry)),
              onChanged: (value) => _review([entry], remove: value != true),
            ),
            onTap: () =>
                _review([entry], remove: reviewed.contains(_id(entry))),
            title: Text(labels[entry.$2] ?? 'تذكير'),
            trailing: Text(DateFormat.jm('ar').format(entry.$1)),
          ),
      ];
    }
    final blocks = <String, List<_Event>>{};
    for (final (date, type) in items) {
      final start = DateTime(
        date.year,
        date.month,
        date.day - (date.weekday + 1) % 7,
      );
      final label = switch (level) {
        0 => DateFormat.y('ar').format(date),
        1 => DateFormat.MMMM('ar').format(date),
        2 => 'أسبوع ${DateFormat.MMMd('ar').format(start)}',
        _ => DateFormat.MMMMEEEEd('ar').format(date),
      };
      (blocks[label] ??= []).add((date, type));
    }
    return [
      for (final e in blocks.entries)
        ExpansionTile(
          key: ValueKey((level, e.key, filter, onlyNew)),
          initiallyExpanded: e.key == blocks.keys.first,
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined, size: 18),
          title: Text('${e.key} · ${e.value.length}'),
          children: groups(e.value, level + 1),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('سجل التذكيرات', style: Theme.of(context).textTheme.titleLarge),
          const Text('آخر تفاعلاتك مع الإشعارات على هذا الجهاز'),
          FutureBuilder<List<_Event>>(
            future: rows,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('تعذّرت قراءة السجل');
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final data = snapshot.requireData;
              if (data.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('عندما تفتح إشعارًا أو تتفاعل معه سيظهر هنا.'),
                );
              }
              final unread = data
                  .where((e) => !reviewed.contains(_id(e)))
                  .toList();
              final visible = (onlyNew ? unread : data)
                  .where((e) => filter == null || e.$2 == filter)
                  .toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      FilterChip(
                        label: Text('غير مقروءة (${unread.length})'),
                        selected: onlyNew,
                        onSelected: (value) => setState(() => onlyNew = value),
                      ),
                      TextButton.icon(
                        onPressed: unread.isEmpty
                            ? null
                            : () => _review(unread),
                        icon: const Icon(Icons.done_all),
                        label: const Text('قراءة الكل'),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final kind in <String?>{
                        null,
                        ...data.map((e) => e.$2),
                      })
                        ChoiceChip(
                          label: Text(labels[kind] ?? 'الكل'),
                          selected: filter == kind,
                          onSelected: (_) => setState(() => filter = kind),
                        ),
                    ],
                  ),
                  if (visible.isEmpty)
                    const Text('لا توجد تفاعلات مطابقة.')
                  else
                    ...groups(visible, 0),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
