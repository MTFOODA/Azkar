import '../../mobile_platform/domain/mobile_runtime.dart';
import '../../tasbeeh/data/electronic_tasbeeh_store.dart';
import '../data/widget_snapshot_refresh.dart';
import '../../home/presentation/home_page.dart';

import 'dart:convert';
import 'dart:typed_data';

import '../data/native_widget_bridge.dart';

import 'dart:async';

import '../../../core/utils/app_logger.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/app_palette.dart';
import '../../../core/providers/app_providers.dart';

import '../data/widget_layout_preferences.dart';

const _widgetCatalog =
    <({String key, String title, String description, IconData icon})>[
      (
        key: 'prayer',
        title: 'مواقيت الصلاة',
        description: 'الصلاة القادمة ومواقيت اليوم',
        icon: Icons.schedule_rounded,
      ),
      (
        key: 'remembrance',
        title: 'صدقة جارية للمتوفى',
        description: 'بطاقات الإهداء والدعاء للمتوفى',
        icon: Icons.volunteer_activism_outlined,
      ),
      (
        key: 'adhkar',
        title: 'أذكار اليوم',
        description: 'ساعة للصباح وساعة للمساء وأذكار وأدعية متجددة',
        icon: Icons.auto_awesome_rounded,
      ),
      (
        key: 'worship',
        title: 'متابعة العبادة اليومية',
        description: '١٧ عبادة يوميًا، وقراءة الكهف يوم الجمعة',
        icon: Icons.checklist_rounded,
      ),
      (
        key: 'ramadan',
        title: 'رمضان والإمساكية',
        description: 'الفجر والإمساك والمغرب والإفطار',
        icon: Icons.nights_stay_rounded,
      ),
      (
        key: 'tasbeeh',
        title: 'المسبحة الإلكترونية',
        description: 'اضغط على الدائرة للتسبيح والانتقال تلقائيًا',
        icon: Icons.spa_rounded,
      ),
    ];

/// Arabic documentation: يضبط ودجات الصفحة الرئيسية والودجات الأصلية المدعومة.
class WidgetSettingsPage extends ConsumerStatefulWidget {
  const WidgetSettingsPage({super.key});

  @override
  ConsumerState<WidgetSettingsPage> createState() => _WidgetSettingsPageState();
}

class _WidgetSettingsPageState extends ConsumerState<WidgetSettingsPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  String? _pending;
  Timer? _cooldown;
  late final TabController _tabs = TabController(length: 2, vsync: this);
  late Future<List<Map<String, Object?>>> _instances;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _instances = ref.read(nativeWidgetBridgeProvider).instances();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cooldown?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  /// يعيد قراءة النسخ بعد الرجوع من نافذة المشغّل حتى عند إلغاء الطلب.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _reloadInstances();
  }

  /// لا تُرجع دالة تحديث الحالة نتيجة الطلب غير المتزامن.
  void _reloadInstances() {
    final next = ref.read(nativeWidgetBridgeProvider).instances();
    setState(() {
      _instances = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final layout = ref.watch(inAppWidgetLayoutProvider);
    final runtime = ref.watch(mobileRuntimeProvider);
    if (!runtime.isNativeMobile) return _inAppTab(layout);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 0,
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'داخل التطبيق'),
            Tab(text: 'شاشة الهاتف'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _inAppTab(layout),
          if (runtime.platform == MobileRuntimePlatform.ios)
            _appleWidgets()
          else
            _launcherTab(),
        ],
      ),
    );
  }

  Widget _inAppTab(InAppWidgetLayout layout) => ListView(
    padding: const EdgeInsets.all(AppPalette.spaceMd),
    children: [
      const Text(
        'اسحب العناصر لتغيير ترتيبها. تطبق الإعدادات مباشرة على الرئيسية.',
      ),
      const SizedBox(height: AppPalette.spaceSm),
      ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: layout.entries.length,
        onReorderItem: (oldIndex, newIndex) => ref
            .read(inAppWidgetLayoutProvider.notifier)
            .reorder(oldIndex, newIndex),
        itemBuilder: (context, index) {
          final entry = layout.entries[index];
          final spec = _widgetCatalog.firstWhere(
            (item) => item.key == entry.key,
          );
          return Card(
            key: ValueKey('in-app-${entry.key}'),
            child: ListTile(
              leading: Icon(spec.icon),
              title: Text(spec.title),
              subtitle: Text(spec.description),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: entry.visible,
                    onChanged: (value) => ref
                        .read(inAppWidgetLayoutProvider.notifier)
                        .update(
                          entry.key,
                          (old) => old.copyWith(visible: value),
                        ),
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.drag_handle_rounded),
                    ),
                  ),
                ],
              ),
              onTap: () => _editInApp(entry),
            ),
          );
        },
      ),
      const SizedBox(height: AppPalette.spaceMd),
      FilledButton.tonalIcon(
        onPressed: () => ref.read(inAppWidgetLayoutProvider.notifier).reset(),
        icon: const Icon(Icons.restart_alt_rounded),
        label: const Text('استعادة الترتيب والإعدادات الافتراضية'),
      ),
    ],
  );

  Future<void> _editInApp(InAppWidgetPreference entry) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _InAppWidgetEditor(
        entry: entry,
        onChange: (updated) => ref
            .read(inAppWidgetLayoutProvider.notifier)
            .update(entry.key, (_) => updated),
      ),
    );
  }

  Widget _appleWidgets() => ListView(
    padding: const EdgeInsets.all(AppPalette.spaceMd),
    children: [
      const Text(
        'اضغط مطوّلًا على مساحة فارغة من الشاشة الرئيسية، ثم اختر تحرير وإضافة أداة. ابحث عن «ذكر و صدقة» واختر الأداة والمقاس المناسبين.',
      ),
      const SizedBox(height: AppPalette.spaceMd),
      Card(
        child: ListTile(
          leading: const Icon(Icons.schedule_rounded),
          title: const Text('مواقيت الصلاة'),
          subtitle: const Text(
            'اضبط موقع الصلاة لعرض مواقيت اليوم والصلاة القادمة.',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/worship/location'),
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.volunteer_activism_outlined),
          title: const Text('دعاء وإهداء'),
          subtitle: const Text(
            'اختر الأذكار والأدعية والإهداءات التي تريد عرضها.',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/worship/widget'),
        ),
      ),
    ],
  );

  Widget _launcherTab() => ListView(
    padding: const EdgeInsets.all(AppPalette.spaceMd),
    children: [
      const Text(
        'اضغط على البطاقة للمعاينة، أو على أيقونة الإضافة لتثبيت الودجت من مشغّل الهاتف.',
      ),
      const SizedBox(height: AppPalette.spaceMd),
      for (final spec in _widgetCatalog)
        Card(
          child: ListTile(
            onTap: ref.read(nativeWidgetBridgeProvider).isSupported
                ? () => _preview(spec.key, spec.title)
                : null,
            leading: Icon(spec.icon),
            title: Text(spec.title),
            subtitle: Text(spec.description),
            trailing: IconButton.filledTonal(
              tooltip: 'إضافة إلى الشاشة الرئيسية',
              onPressed: _pending == null ? () => _pin(spec.key) : null,
              icon: _pending == spec.key
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_to_home_screen_rounded),
            ),
          ),
        ),
      const SizedBox(height: AppPalette.spaceMd),
      Text('النسخ الموجودة', style: Theme.of(context).textTheme.titleMedium),
      FutureBuilder<List<Map<String, Object?>>>(
        future: _instances,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const ListTile(title: Text('جارٍ قراءة الودجات المثبتة…'));
          }
          if (snapshot.hasError) {
            return ListTile(
              title: const Text('تعذر قراءة النسخ المثبتة.'),
              trailing: IconButton(
                onPressed: _reloadInstances,
                icon: const Icon(Icons.refresh),
              ),
            );
          }
          final instances = snapshot.data ?? const [];
          if (instances.isEmpty) {
            return const ListTile(
              title: Text('لم يتم تثبيت ودجت من التطبيق بعد.'),
            );
          }
          return Column(
            children: [
              for (final (index, instance) in instances.indexed)
                Builder(
                  builder: (context) {
                    final id = (instance['id'] as num).toInt();
                    final key = instance['key'] as String;
                    final spec = _widgetCatalog.firstWhere(
                      (item) => item.key == key,
                    );
                    final configurable = !{
                      'prayer',
                      'remembrance',
                    }.contains(key);
                    return Card(
                      child: ListTile(
                        title: Text(spec.title),
                        subtitle: Text('النسخة ${index + 1}'),
                        onTap: configurable
                            ? null
                            : () => context.push(
                                key == 'prayer'
                                    ? '/worship/location'
                                    : '/worship/widget',
                              ),
                        trailing: IconButton(
                          tooltip: 'تخصيص النسخة',
                          onPressed: () => _editNative(
                            id,
                            key,
                            spec.title,
                            instance['settings'] as String? ?? '{}',
                          ),
                          icon: const Icon(Icons.tune_rounded),
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    ],
  );

  Future<void> _preview(String key, String title) async {
    final bridge = ref.read(nativeWidgetBridgeProvider);
    final refresh = ref.read(widgetSnapshotRefreshProvider).refresh(key);
    final add = await showDialog<bool>(
      context: context,
      builder: (context) => _LauncherPreview(
        title: title,
        widgetKey: key,
        bridge: bridge,
        refresh: refresh,
      ),
    );
    if (add == true && mounted) await _pin(key);
  }

  /// يرسل طلباً واحداً ويترك تأكيد الإضافة للمشغّل.
  Future<void> _pin(String key) async {
    if (_pending != null) return;
    setState(() {
      _pending = key;
    });
    final bridge = ref.read(nativeWidgetBridgeProvider);
    var message =
        'اضغط مطولاً على الشاشة الرئيسية واختر الأدوات ثم «ذكر و صدقة».';
    try {
      if (await bridge.supportsPin()) {
        if (!mounted) return;
        unawaited(ref.read(widgetSnapshotRefreshProvider).refresh(key));
        final submitted = await bridge.requestPin(key);
        if (!mounted) return;
        message = submitted
            ? 'أُرسل الطلب. أكّد الإضافة من مشغّل الهاتف.'
            : 'لم يقبل المشغّل الطلب. أضف الودجت من قائمة الأدوات.';
        if (submitted) _reloadInstances();
      }
    } catch (error, stack) {
      AppLogger.warning('Pin request failed for $key', error, stack);
      message = 'تعذّر طلب الإضافة. حاول مرة أخرى.';
    } finally {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
        _cooldown = Timer(const Duration(milliseconds: 900), () {
          if (mounted) {
            setState(() {
              _pending = null;
            });
          }
        });
      }
    }
  }

  Future<void> _editNative(
    int id,
    String key,
    String title,
    String settings,
  ) async {
    final bridge = ref.read(nativeWidgetBridgeProvider);
    final saved = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _NativeWidgetEditor(
        title: title,
        widgetKey: key,
        id: id,
        settings: jsonDecode(settings),
        bridge: bridge,
      ),
    );
    if (!mounted || saved == null) return;
    try {
      await bridge.saveInstance(id, saved);
      if (mounted) _reloadInstances();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ إعدادات نسخة الودجت.')),
        );
      }
    } on Object catch (error, stack) {
      AppLogger.warning("Widget settings save failed", error, stack);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: const Text('تعذّر حفظ الإعدادات.')));
      }
    }
  }
}

class _InAppWidgetEditor extends StatefulWidget {
  const _InAppWidgetEditor({required this.entry, required this.onChange});
  final InAppWidgetPreference entry;
  final ValueChanged<InAppWidgetPreference> onChange;

  @override
  State<_InAppWidgetEditor> createState() => _InAppWidgetEditorState();
}

class _InAppWidgetEditorState extends State<_InAppWidgetEditor> {
  late InAppWidgetPreference value = widget.entry;

  void _set(InAppWidgetPreference next) {
    setState(() => value = next);
    widget.onChange(next);
  }

  @override
  Widget build(BuildContext context) {
    final spec = _widgetCatalog.firstWhere((item) => item.key == value.key);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(spec.title, style: Theme.of(context).textTheme.titleLarge),
            IgnorePointer(child: configuredHomeWidget(context, value)),
            TextButton(
              onPressed: () => _set(InAppWidgetPreference(key: value.key)),
              child: const Text('استعادة الافتراضي'),
            ),
            DropdownButtonFormField<String>(
              key: ValueKey(value.size),
              initialValue: value.size,
              decoration: const InputDecoration(labelText: 'حجم العنصر'),
              items: const [
                DropdownMenuItem(value: 'compact', child: Text('مضغوط')),
                DropdownMenuItem(value: 'standard', child: Text('قياسي')),
                DropdownMenuItem(value: 'expanded', child: Text('موسع')),
              ],
              onChanged: (size) => _set(value.copyWith(size: size)),
            ),
            DropdownButtonFormField<String>(
              key: ValueKey(value.theme),
              initialValue: value.theme,
              decoration: const InputDecoration(labelText: 'المظهر'),
              items: const [
                DropdownMenuItem(value: 'system', child: Text('حسب النظام')),
                DropdownMenuItem(value: 'light', child: Text('فاتح')),
                DropdownMenuItem(value: 'dark', child: Text('داكن')),
              ],
              onChanged: (theme) => _set(
                value.copyWith(
                  theme: theme,
                  backgroundColor: 0,
                  autoSky: false,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text('شفافية الخلفية'),
            Slider(
              value: value.opacity,
              min: .35,
              max: 1,
              divisions: 13,
              onChanged: (opacity) => _set(value.copyWith(opacity: opacity)),
            ),
            const Text('حجم النص'),
            Slider(
              value: value.textScale,
              min: .75,
              max: 1.5,
              divisions: 15,
              onChanged: (scale) => _set(value.copyWith(textScale: scale)),
            ),
            SwitchListTile(
              title: const Text('عرض المعلومات الثانوية'),
              value: value.showDetails,
              onChanged: (show) => _set(value.copyWith(showDetails: show)),
            ),
            if (value.key == 'ramadan') ...[
              SwitchListTile(
                title: const Text('عرض العد التنازلي'),
                value: value.countdown,
                onChanged: (v) => _set(value.copyWith(countdown: v)),
              ),
              SwitchListTile(
                title: const Text('سماء تلقائية'),
                value: value.autoSky,
                onChanged: (v) => _set(value.copyWith(autoSky: v)),
              ),
              SwitchListTile(
                title: const Text('الحركة الزخرفية عند توفرها'),
                value: value.animate,
                onChanged: (animate) => _set(value.copyWith(animate: animate)),
              ),
            ],
            TextButton(
              onPressed: () => _set(value.copyWith(backgroundColor: 0)),
              child: const Text('لون المظهر التلقائي'),
            ),
            Wrap(
              spacing: 10,
              children: [
                for (final color in const [
                  0xff102a23,
                  0xfff4f1e7,
                  0xff153b57,
                  0xff5c2b45,
                ])
                  IconButton(
                    tooltip: 'لون الخلفية',
                    onPressed: () => _set(
                      value.copyWith(backgroundColor: color, autoSky: false),
                    ),
                    style: IconButton.styleFrom(backgroundColor: Color(color)),
                    icon: Icon(
                      value.backgroundColor == color
                          ? Icons.check
                          : Icons.circle,
                      color: color == 0xfff4f1e7 ? Colors.black : Colors.white,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NativeWidgetEditor extends StatefulWidget {
  const _NativeWidgetEditor({
    required this.title,
    required this.widgetKey,
    required this.id,
    required this.settings,
    required this.bridge,
  });
  final int id;
  final Map<String, dynamic> settings;
  final NativeWidgetBridge bridge;
  final String title;
  final String widgetKey;
  @override
  State<_NativeWidgetEditor> createState() => _NativeWidgetEditorState();
}

class _NativeWidgetEditorState extends State<_NativeWidgetEditor> {
  bool get _original =>
      widget.widgetKey == 'prayer' || widget.widgetKey == 'remembrance';
  late String theme, size, numerals, dhikrId;
  late int morning, evening;
  late bool published;

  TimeOfDay _time(int minute) =>
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
  Future<void> _pickWindow(bool am) async {
    final result = await showTimePicker(
      context: context,
      initialTime: _time(am ? morning : evening),
    );
    if (result == null || !mounted) return;
    final value = result.hour * 60 + result.minute;
    final difference = (value - (am ? evening : morning)).abs();
    if (difference < 60 || difference > 1380) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اترك ساعة على الأقل بين الفترتين')),
      );
      return;
    }
    _change(() {
      if (am) {
        morning = value;
      } else {
        evening = value;
      }
    });
  }

  late double scale, alpha;
  late bool showSecondary, autoSky, countdown;
  late int color;
  Timer? _timer;
  Uint8List? _png;
  int _generation = 0;

  /// استعادة القيم الخاصة بمعرّف النسخة عند كل فتح.
  void _load(Map<String, dynamic> v) {
    published = v['published'] == true;
    morning = v['morning'] ?? 420;
    evening = v['evening'] ?? 1080;
    theme = v['theme'] ?? (_original ? 'dark' : 'system');
    size = v['size'] ?? 'standard';
    numerals = v['numerals'] ?? 'arabic';
    dhikrId = v['dhikrId'] ?? 'subhan_allah';
    scale = (v['textScale'] as num?)?.toDouble() ?? 1;
    alpha = ((v['backgroundAlpha'] ?? 255) / 255.0).clamp(.2, 1.0);
    color = v['backgroundColor'] ?? 0;
    showSecondary = v['hideSecondary'] != true;
    autoSky = v['autoSky'] != false;
    countdown = v['countdown'] != false;
  }

  Map<String, Object?> get _values => {
    if (widget.widgetKey == 'adhkar') ...{
      'published': published,
      'morning': morning,
      'evening': evening,
    },
    'theme': theme,
    'size': size,
    'numerals': numerals,
    'textScale': scale,
    'backgroundAlpha': (alpha * 255).round(),
    'backgroundColor': color,
    'hideSecondary': !showSecondary,
    if (widget.widgetKey == 'tasbeeh') 'dhikrId': dhikrId,

    'autoSky': autoSky,
    'countdown': countdown,
  };
  @override
  void initState() {
    super.initState();
    _load(widget.settings);
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// نجمع تغييرات المنزلق ولا نسمح لرد قديم باستبدال المعاينة الجديدة.
  void _schedule() {
    _timer?.cancel();
    final generation = ++_generation;
    _timer = Timer(const Duration(milliseconds: 150), () async {
      try {
        final image = await widget.bridge.previewInstance(widget.id, _values);
        if (mounted && generation == _generation) {
          setState(() {
            _png = image;
          });
        }
      } catch (e, stack) {
        AppLogger.warning('Widget preview failed', e, stack);
      }
    });
  }

  void _change(VoidCallback update) {
    setState(update);
    _schedule();
  }

  void _restoreDefaults() => _change(() => _load({}));

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_png case final bytes?)
            Image.memory(bytes, gaplessPlayback: true, fit: BoxFit.contain)
          else
            const Text("معاينة نسخة الهاتف"),
          if (widget.widgetKey == 'ramadan' ||
              widget.widgetKey == 'prayer') ...[
            SwitchListTile(
              title: const Text('سماء تلقائية'),
              value: autoSky,
              onChanged: (v) => _change(() => autoSky = v),
            ),
            if (widget.widgetKey == 'ramadan')
              SwitchListTile(
                title: const Text('عرض العد التنازلي'),
                value: countdown,
                onChanged: (v) => _change(() => countdown = v),
              ),
          ],
          DropdownButtonFormField<String>(
            key: ValueKey(theme),
            initialValue: theme,
            decoration: const InputDecoration(labelText: 'المظهر'),
            items: const [
              DropdownMenuItem(value: 'system', child: Text('حسب النظام')),
              DropdownMenuItem(value: 'light', child: Text('فاتح')),
              DropdownMenuItem(value: 'dark', child: Text('داكن')),
            ],
            onChanged: (value) => _change(() {
              theme = value ?? 'system';
              color = 0;
              autoSky = false;
            }),
          ),
          if (widget.widgetKey == 'adhkar') ...[
            SwitchListTile(
              title: const Text('نصوصي المنشورة'),
              subtitle: const Text(
                'أضف نصوصك القصيرة إلى الأذكار المتنوعة بين الفترتين',
              ),
              value: published,
              onChanged: (v) => _change(() => published = v),
            ),
            for (final am in [true, false])
              ListTile(
                leading: Icon(
                  am ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
                ),
                title: Text(am ? 'ساعة أذكار الصباح' : 'ساعة أذكار المساء'),
                subtitle: Text(_time(am ? morning : evening).format(context)),
                onTap: () => _pickWindow(am),
              ),
            const Text('خارج الفترتين تظهر أذكار وأدعية متنوعة كل ١٠ ثوانٍ.'),
          ],
          if (widget.widgetKey == 'tasbeeh')
            DropdownButtonFormField<String>(
              key: ValueKey(dhikrId),
              initialValue: dhikrId,
              decoration: const InputDecoration(
                labelText: 'الذكر في هذه النسخة',
              ),
              isExpanded: true,
              items: [
                for (final d in allDhikr.where(
                  (d) => electronicDhikr.contains(d) || d.$1 == dhikrId,
                ))
                  DropdownMenuItem(
                    value: d.$1,
                    child: Text(d.$2, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) =>
                  _change(() => dhikrId = value ?? 'subhan_allah'),
            ),
          if (!_original) ...[
            DropdownButtonFormField<String>(
              key: ValueKey(size),
              initialValue: size,
              decoration: const InputDecoration(labelText: 'الحجم'),
              items: const [
                DropdownMenuItem(value: 'compact', child: Text('مضغوط')),
                DropdownMenuItem(value: 'standard', child: Text('قياسي')),
                DropdownMenuItem(value: 'expanded', child: Text('موسع')),
              ],
              onChanged: (value) => _change(() => size = value ?? 'standard'),
            ),
          ],
          Text('حجم النص · ${(scale * 100).round()}٪'),
          Slider(
            value: scale,
            min: .7,
            max: 1.5,
            divisions: 16,
            onChanged: (value) => _change(() => scale = value),
          ),
          const Text('شفافية الخلفية'),
          Slider(
            value: alpha,
            min: .2,
            max: 1,
            divisions: 16,
            onChanged: (value) => _change(() => alpha = value),
          ),
          if (widget.widgetKey == 'prayer' || widget.widgetKey == 'ramadan')
            SwitchListTile(
              title: const Text('عرض التفاصيل'),
              value: showSecondary,
              onChanged: (value) => _change(() => showSecondary = value),
            ),
          TextButton(
            onPressed: () => _change(() => color = 0),
            child: const Text('لون المظهر التلقائي'),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final item in const [
                0xff102a23,
                0xfff4f1e7,
                0xff153b57,
                0xff5c2b45,
              ])
                IconButton(
                  onPressed: () => _change(() {
                    color = item;
                    autoSky = false;
                  }),
                  style: IconButton.styleFrom(backgroundColor: Color(item)),
                  icon: const Icon(Icons.circle, color: Colors.white),
                ),
            ],
          ),
          if (widget.widgetKey != "remembrance" && widget.widgetKey != "adhkar")
            DropdownButtonFormField<String>(
              key: ValueKey(numerals),
              initialValue: numerals,
              decoration: const InputDecoration(labelText: 'الأرقام'),
              items: const [
                DropdownMenuItem(value: 'arabic', child: Text('عربية')),
                DropdownMenuItem(value: 'latin', child: Text('لاتينية')),
              ],
              onChanged: (value) => _change(() => numerals = value ?? 'arabic'),
            ),
        ],
      ),
    ),
    actions: [
      TextButton.icon(
        onPressed: _restoreDefaults,
        icon: const Icon(Icons.restart_alt_rounded),
        label: const Text('افتراضي'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _values),

        child: const Text('حفظ'),
      ),
    ],
  );
}

class _LauncherPreview extends StatefulWidget {
  const _LauncherPreview({
    required this.title,
    required this.widgetKey,
    required this.bridge,
    required this.refresh,
  });
  final String title, widgetKey;
  final NativeWidgetBridge bridge;
  final Future<void> refresh;
  @override
  State<_LauncherPreview> createState() => _LauncherPreviewState();
}

class _LauncherPreviewState extends State<_LauncherPreview> {
  String size = 'standard';
  late Future<Uint8List?> image = _render(size);

  Future<Uint8List?> _render(String selected) async {
    await widget.refresh.timeout(const Duration(seconds: 8), onTimeout: () {});
    return widget.bridge.previewCatalog(widget.widgetKey, selected);
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    child: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const CloseButton(),
              ],
            ),
            const SizedBox(height: 16),
            FutureBuilder<Uint8List?>(
              future: image,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 110,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final bytes = snapshot.data;
                if (bytes == null) {
                  return TextButton.icon(
                    onPressed: () {
                      final next = _render(size);
                      setState(() {
                        image = next;
                      });
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة تحميل المعاينة'),
                  );
                }
                return Image.memory(
                  bytes,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  semanticLabel: widget.title,
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              children: [
                for (final choice in const [
                  ('compact', 'صغير'),
                  ('standard', 'قياسي'),
                  ('expanded', 'كبير'),
                ])
                  ChoiceChip(
                    label: Text(choice.$2),
                    selected: choice.$1 == size,
                    showCheckmark: false,
                    onSelected: (_) {
                      final next = _render(choice.$1);
                      setState(() {
                        size = choice.$1;
                        image = next;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'المقاس للتجربة. غيّره على الشاشة الرئيسية بعد التثبيت، وخصّص الخط والألوان من النسخ الموجودة.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.add_to_home_screen),
              label: const Text('إضافة للشاشة'),
            ),
          ],
        ),
      ),
    ),
  );
}
