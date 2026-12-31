import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sembast/sembast.dart';

import '../../../core/storage/local_database.dart';

const inAppWidgetKeys = <String>['worship', 'ramadan'];

/// Arabic documentation: إعدادات عنصر ودجت داخل الصفحة الرئيسية.
@immutable
class InAppWidgetPreference {
  const InAppWidgetPreference({
    required this.key,
    this.visible = true,
    this.size = 'standard',
    this.theme = 'system',
    this.backgroundColor = 0,
    this.opacity = 1,
    this.textScale = 1,
    this.showDetails = true,
    this.animate = true,
    this.autoSky = true,
    this.countdown = true,
  });

  final String key;
  final bool visible;
  final String size;
  final String theme;
  final int backgroundColor;
  final double opacity;
  final double textScale;
  final bool showDetails;
  final bool animate;
  final bool autoSky;
  final bool countdown;

  InAppWidgetPreference copyWith({
    bool? visible,
    String? size,
    String? theme,
    int? backgroundColor,
    double? opacity,
    double? textScale,
    bool? showDetails,
    bool? animate,
    bool? autoSky,
    bool? countdown,
  }) => InAppWidgetPreference(
    key: key,
    visible: visible ?? this.visible,
    size: size ?? this.size,
    theme: theme ?? this.theme,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    opacity: opacity ?? this.opacity,
    textScale: textScale ?? this.textScale,
    showDetails: showDetails ?? this.showDetails,
    animate: animate ?? this.animate,
    autoSky: autoSky ?? this.autoSky,
    countdown: countdown ?? this.countdown,
  );

  Map<String, Object?> toJson() => {
    'key': key,
    'visible': visible,
    'size': size,
    'theme': theme,
    'background_color': backgroundColor,
    'opacity': opacity,
    'text_scale': textScale,
    'show_details': showDetails,
    'animate': animate,
    'autoSky': autoSky,
    'countdown': countdown,
  };

  factory InAppWidgetPreference.fromJson(Map value) {
    final key = value['key'];
    if (key is! String || !inAppWidgetKeys.contains(key)) {
      throw const FormatException('Unknown in-app widget key.');
    }
    return InAppWidgetPreference(
      key: key,
      visible: value['visible'] as bool? ?? true,
      size: const {'compact', 'standard', 'expanded'}.contains(value['size'])
          ? value['size'] as String
          : 'standard',
      theme: const {'system', 'light', 'dark'}.contains(value['theme'])
          ? value['theme'] as String
          : 'system',
      backgroundColor: (value['background_color'] as num?)?.toInt() ?? 0,
      opacity: ((value['opacity'] as num?)?.toDouble() ?? 1).clamp(0, 1),
      textScale: ((value['text_scale'] as num?)?.toDouble() ?? 1).clamp(
        .75,
        1.5,
      ),
      showDetails: value['show_details'] as bool? ?? true,
      animate: value['animate'] as bool? ?? true,
      autoSky: value['autoSky'] as bool? ?? true,
      countdown: value['countdown'] as bool? ?? true,
    );
  }
}

/// Arabic documentation: ترتيب وإظهار عناصر الرئيسية محفوظان محلياً على الجهاز.
@immutable
class InAppWidgetLayout {
  InAppWidgetLayout(List<InAppWidgetPreference> entries)
    : entries = List.unmodifiable(entries);

  final List<InAppWidgetPreference> entries;
  static InAppWidgetLayout defaults() => InAppWidgetLayout([
    for (final key in inAppWidgetKeys) InAppWidgetPreference(key: key),
  ]);

  InAppWidgetPreference forKey(String key) => entries.firstWhere(
    (entry) => entry.key == key,
    orElse: () => InAppWidgetPreference(key: key),
  );
}

/// Arabic documentation: يخزن تفضيلات ودجات الصفحة الرئيسية محلياً.
class InAppWidgetLayoutStore {
  InAppWidgetLayoutStore({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? LocalDatabase.instance;
  final Future<Database> Function() _databaseProvider;
  final _store = stringMapStoreFactory.store(LocalStores.preferences);
  static const _record = 'in-app-widget-layout:v1';

  Future<InAppWidgetLayout> read() async {
    final db = await _databaseProvider();
    final row = await _store.record(_record).get(db);
    if (row == null || row['entries'] is! List) {
      return InAppWidgetLayout.defaults();
    }
    try {
      final rows = (row['entries'] as List).whereType<Map>().where(
        (e) => !const {'quran', 'quran_program', 'tasbeeh'}.contains(e['key']),
      );
      final entries = rows
          .map(InAppWidgetPreference.fromJson)
          .toList(growable: false);
      if (entries.length != inAppWidgetKeys.length ||
          entries.map((entry) => entry.key).toSet().length !=
              inAppWidgetKeys.length ||
          !entries.every((entry) => inAppWidgetKeys.contains(entry.key))) {
        return InAppWidgetLayout.defaults();
      }
      return InAppWidgetLayout(entries);
    } on FormatException {
      return InAppWidgetLayout.defaults();
    }
  }

  Future<void> save(InAppWidgetLayout layout) async {
    if (layout.entries.length != inAppWidgetKeys.length ||
        layout.entries.map((entry) => entry.key).toSet().length !=
            inAppWidgetKeys.length ||
        !layout.entries.every((entry) => inAppWidgetKeys.contains(entry.key))) {
      throw ArgumentError(
        'Widget layout must contain every known widget once.',
      );
    }
    final db = await _databaseProvider();
    await _store.record(_record).put(db, {
      'version': 1,
      'entries': layout.entries.map((entry) => entry.toJson()).toList(),
    });
  }
}

/// Arabic documentation: يطبق تفضيلات الترتيب والعرض ويحفظها بين مرات التشغيل.
class InAppWidgetLayoutController extends Notifier<InAppWidgetLayout> {
  final InAppWidgetLayoutStore _store = InAppWidgetLayoutStore();

  @override
  InAppWidgetLayout build() {
    unawaited(_load());
    return InAppWidgetLayout.defaults();
  }

  Future<void> _load() async {
    final value = await _store.read();
    if (ref.mounted) state = value;
  }

  Future<void> replace(InAppWidgetLayout next) async {
    state = next;
    await _store.save(next);
  }

  Future<void> update(
    String key,
    InAppWidgetPreference Function(InAppWidgetPreference) change,
  ) async {
    final entries = [
      for (final entry in state.entries)
        if (entry.key == key) change(entry) else entry,
    ];
    await replace(InAppWidgetLayout(entries));
  }

  Future<void> reorder(int oldIndex, int newIndex) async {
    final entries = [...state.entries];
    // يمرر onReorderItem موضع الإدراج بعد إزالة العنصر.
    final item = entries.removeAt(oldIndex);
    entries.insert(newIndex, item);
    await replace(InAppWidgetLayout(entries));
  }

  Future<void> reset() => replace(InAppWidgetLayout.defaults());
}

final inAppWidgetLayoutProvider =
    NotifierProvider<InAppWidgetLayoutController, InAppWidgetLayout>(
      InAppWidgetLayoutController.new,
    );
