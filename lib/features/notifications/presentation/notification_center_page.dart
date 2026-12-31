import '../../quran/data/quran_program_store.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/app_palette.dart';
import '../../../core/design/companion.dart';
import 'notification_history.dart';
import '../../../core/providers/app_providers.dart';
import '../../notifications/domain/local_notification.dart';
import '../../reminders/domain/reminder_preferences.dart';

/// Arabic documentation: يعرض إعدادات التنبيه المسجلة وحالة دعم المنصة بوضوح.
class NotificationCenterPage extends ConsumerStatefulWidget {
  const NotificationCenterPage({super.key});

  @override
  ConsumerState<NotificationCenterPage> createState() =>
      _NotificationCenterPageState();
}

class _NotificationCenterPageState
    extends ConsumerState<NotificationCenterPage> {
  ReminderPreferences _preferences = ReminderPreferences.defaults;
  NotificationPermissionState _permission =
      NotificationPermissionState.unsupported;
  int _registeredCount = 0;
  bool _loading = true;
  bool _saving = false;
  int _fullAmount = 20;
  String? _userId;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// Arabic documentation: يقرأ الإعدادات والتسجيلات الفعلية للمنصة.
  Future<void> _load() async {
    final userId = ref.read(localUserIdProvider);
    final values = await Future.wait<Object?>([
      ref.read(reminderPreferencesLocalStoreProvider).read(userId),
      ref.read(localNotificationServiceProvider).permissionState(),
    ]);
    final active = ref.read(localNotificationServiceProvider);
    active.setActiveAccount(userId);
    await active.adoptNativeSchedules(userId);
    final schedules = await active.registeredSchedules(userId);
    _fullAmount = await QuranProgramStore().readAmount(full: true);
    if (!mounted) return;
    setState(() {
      _userId = userId;
      _preferences =
          (values[0] as LocalReminderPreferencesState?)?.preferences ??
          ReminderPreferences.defaults;
      _permission = values[1] as NotificationPermissionState;
      _registeredCount = schedules.length;
      _loading = false;
    });
  }

  /// Arabic documentation: يحفظ التغيير محلياً ويطلب مزامنة الإعدادات القائمة.
  Future<void> _save(ReminderPreferences next) async {
    final userId = _userId;
    if (userId == null || _saving) return;
    setState(() {
      _saving = true;
      _preferences = next;
    });
    try {
      await ref
          .read(localReminderSchedulingEngineProvider)
          .saveLocalPreferencesAndReconcile(userId: userId, preferences: next);
      if (!mounted) return;
      final account = ref.read(accountSessionProvider);
      if (account != null) {
        final result = await ref
            .read(reminderPreferencesSyncServiceProvider)
            .sync(userId);
        if (!mounted) return;
        if (result.status == ReminderSyncStatus.conflict) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'توجد تغييرات متعارضة؛ راجع إعدادات التذكير لحسمها.',
              ),
            ),
          );
        } else {
          setState(() => _preferences = result.preferences);
        }
      } else {
        setState(() => _preferences = next);
      }
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('تعذّر تحديث الجدول: $error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _wirdTime(bool morning) {
    final id = morning ? 'quran-morning' : 'quran-evening';
    final title = morning ? 'ورد الصباح' : 'ورد المساء';
    final previous = _preferences.configurations
        .where((e) => e.id == id)
        .firstOrNull;
    final value =
        previous?.parameters['time'] as String? ??
        (morning ? '07:00' : '20:00');
    final time = TimeOfDay(
      hour: int.parse(value.substring(0, 2)),
      minute: int.parse(value.substring(3)),
    );
    Future<void> update(bool enabled, String clock) => _save(
      _preferences.copyWith(
        configurations: [
          for (final c in _preferences.configurations)
            if (c.id != id) c,
          ReminderConfiguration(
            id: id,
            kind: 'custom_daily_remembrance',
            enabled: enabled,
            parameters: {
              'time': clock,
              'title': title,
              'recurrence': 'daily',
              'text': 'حان وقت $title من القرآن الكريم. اضغط للقراءة من موضعك.',
            },
          ),
        ],
      ),
    );
    return ListTile(
      leading: Icon(
        morning ? Icons.light_mode_outlined : Icons.bedtime_outlined,
      ),
      title: Text(title),
      subtitle: Text('${time.format(context)} · اضغط لتغيير الوقت'),
      trailing: Switch(
        value: previous?.enabled ?? false,
        onChanged: _saving ? null : (v) => update(v, value),
      ),
      onTap: _saving
          ? null
          : () async {
              final next = await showTimePicker(
                context: context,
                initialTime: time,
              );
              if (next != null && mounted) {
                await update(
                  true,
                  "${next.hour.toString().padLeft(2, '0')}:${next.minute.toString().padLeft(2, '0')}",
                );
              }
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final service = ref.read(localNotificationServiceProvider);
    return ListView(
      padding: const EdgeInsets.all(AppPalette.spaceMd),
      children: [
        const CompanionHeading(
          'مركز الإشعارات',
          'تذكيراتك وتفضيلاتك في مكان واحد.',
          Icons.notifications_none,
        ),
        if (_userId != null) NotificationHistory(userId: _userId!),
        Card(
          child: ListTile(
            leading: Icon(
              _permission == NotificationPermissionState.granted
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
            ),
            title: Text(switch (_permission) {
              NotificationPermissionState.granted => 'إذن الإشعارات مفعّل',
              NotificationPermissionState.denied => 'إذن الإشعارات غير مفعّل',
              NotificationPermissionState.unsupported =>
                'الإشعارات غير مدعومة على هذا النظام',
            }),
            subtitle: Text(
              service.isSupported
                  ? 'الجدولة محلية ويظل وقت التسليم خاضعاً لنظام التشغيل.'
                  : 'تظل الإعدادات قابلة للعرض؛ لا تُجدول إشعارات المتصفح أو سطح المكتب.',
            ),
            onTap: service.isSupported
                ? () async {
                    await context.push('/worship/notifications');
                    await _load();
                  }
                : null,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.schedule_outlined),
            title: const Text('جداول مسجلة مع النظام'),
            subtitle: Text(
              '$_registeredCount تنبيهاً مسجلاً حالياً. هذا الرقم لا يؤكد التسليم.',
            ),
            trailing: const Icon(Icons.info_outline),
          ),
        ),
        const SizedBox(height: 12),
        Text('التذكيرات', style: Theme.of(context).textTheme.titleLarge),
        SwitchListTile(
          title: const Text('مواقيت الصلوات الخمس'),
          subtitle: const Text(
            'يستخدم مفتاحاً مشتركاً للمواقيت الخمسة من إعدادات الصلاة.',
          ),
          value: _preferences.prayerTimeNotificationsEnabled,
          onChanged: _saving
              ? null
              : (value) => _save(
                  _preferences.copyWith(prayerTimeNotificationsEnabled: value),
                ),
        ),
        SwitchListTile(
          title: const Text('أذكار الصباح'),
          subtitle: Text(_preferences.morningAzkarTime),
          value: _preferences.morningAzkarEnabled,
          onChanged: _saving
              ? null
              : (value) =>
                    _save(_preferences.copyWith(morningAzkarEnabled: value)),
        ),
        SwitchListTile(
          title: const Text('أذكار المساء'),
          subtitle: Text(_preferences.eveningAzkarTime),
          value: _preferences.eveningAzkarEnabled,
          onChanged: _saving
              ? null
              : (value) =>
                    _save(_preferences.copyWith(eveningAzkarEnabled: value)),
        ),
        SwitchListTile(
          title: const Text('سورة الكهف يوم الجمعة'),
          subtitle: Text(_preferences.fridayKahfTime),
          value: _preferences.fridayKahfEnabled,
          onChanged: _saving
              ? null
              : (value) =>
                    _save(_preferences.copyWith(fridayKahfEnabled: value)),
        ),
        SwitchListTile(
          title: const Text('تسبيح ما بعد الصلاة'),
          subtitle: Text(
            'بعد ${_preferences.postPrayerDelayMinutes} دقيقة من تسجيل الصلاة',
          ),
          value: _preferences.postPrayerTasbeehEnabled,
          onChanged: _saving
              ? null
              : (value) => _save(
                  _preferences.copyWith(postPrayerTasbeehEnabled: value),
                ),
        ),
        Text('ورد القرآن', style: Theme.of(context).textTheme.titleLarge),
        _wirdTime(true),
        _wirdTime(false),
        DropdownButtonFormField<int>(
          initialValue: _fullAmount,
          decoration: const InputDecoration(
            labelText: 'حجم الورد الكامل صباحًا ومساءً',
          ),
          items: [
            for (final n in [20, 40, 60, 100])
              DropdownMenuItem(value: n, child: Text('$n آية')),
          ],
          onChanged: (n) async {
            if (n != null) {
              await QuranProgramStore().saveAmount(n, full: true);
              if (mounted) setState(() => _fullAmount = n);
            }
          },
        ),
        SwitchListTile(
          title: const Text('متابعة الصلاة والورد'),
          subtitle: const Text(
            '«صليت» يرسل ورد الصلاة، و«لسه» يذكّرك مرة واحدة بعد ١٠ دقائق.',
          ),
          value: _preferences.prayerRemindersEnabled,
          onChanged: _saving
              ? null
              : (v) => _save(_preferences.copyWith(prayerRemindersEnabled: v)),
        ),
        ListTile(
          leading: const Icon(Icons.menu_book_rounded),
          title: const Text('ورد الصلاة وعدد الآيات'),
          onTap: () => context.push('/quran/program'),
        ),
        const Card(
          child: ListTile(
            leading: Icon(Icons.history),
            title: Text('سجل التسليم والقراءة'),
            subtitle: Text(
              'لا تكشف واجهات النظام الحالية عن سجل موثوق للتسليم أو القراءة. يعرض التطبيق التسجيل مع النظام فقط ولا يستنتج أن التنبيه وصل أو قُرئ.',
            ),
          ),
        ),
        FilledButton.tonalIcon(
          onPressed: () => context.push('/worship/reminders'),
          icon: const Icon(Icons.tune),
          label: const Text('إعدادات الأوقات والموقع'),
        ),
      ],
    );
  }
}
