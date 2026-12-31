import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../worship/presentation/daily_worship_summary_card.dart';
import '../../prayer_tracking/domain/prayer_completion_state_machine.dart';
import '../../reminders/domain/reminder_preferences.dart';

/// Shows the local daily and historical worship summary directly on Home.
final worshipRefreshProvider = Provider<Object>((ref) => Object());

class HomeDailyWorshipSection extends ConsumerStatefulWidget {
  const HomeDailyWorshipSection({super.key, this.showDetails = true});
  final bool showDetails;

  @override
  ConsumerState<HomeDailyWorshipSection> createState() =>
      _HomeDailyWorshipSectionState();
}

class _HomeDailyWorshipSectionState
    extends ConsumerState<HomeDailyWorshipSection> {
  Future<_HomeWorshipData>? _data;
  Object? _revision;
  String? _loadedUserId;

  Timer? _rollover;

  @override
  void initState() {
    super.initState();
    _scheduleRollover();
  }

  void _scheduleRollover() {
    final now = DateTime.now();
    _rollover = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      () {
        if (!mounted) return;
        ref.invalidate(worshipRefreshProvider);
        _scheduleRollover();
      },
    );
  }

  @override
  void dispose() {
    _rollover?.cancel();
    super.dispose();
  }

  Future<_HomeWorshipData> _load(String userId) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final settings =
        (await ref.read(reminderPreferencesLocalStoreProvider).read(userId))
            ?.preferences ??
        ReminderPreferences.defaults;
    final location = await ref
        .read(localPrayerScheduleLocationStoreProvider)
        .resolve(userId: userId, preferences: settings);
    final allStates = await ref
        .read(localPrayerCompletionStoreProvider)
        .occurrencesForAccount(userId: userId);
    final states = allStates
        .where(
          (state) =>
              state.identity.localDate.year == today.year &&
              state.identity.localDate.month == today.month &&
              state.identity.localDate.day == today.day,
        )
        .toList(growable: false);
    return _HomeWorshipData(userId, today, states, location == null);
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(localUserIdProvider);
    final revision = ref.watch(worshipRefreshProvider);
    if (_loadedUserId != userId || revision != _revision) {
      _revision = revision;
      _loadedUserId = userId;
      _data = _load(userId);
    }
    return FutureBuilder<_HomeWorshipData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.checklist_rounded),
              title: Text('متابعة العبادة اليومية'),
              subtitle: Text('جارٍ قراءة سجل اليوم…'),
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Card(
            child: ListTile(
              title: const Text('متابعة العبادة اليومية'),
              subtitle: const Text('افتح سجل العبادة على الهاتف.'),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: () => context.push('/worship'),
            ),
          );
        }
        final data = snapshot.requireData;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (data.needsLocation && widget.showDetails)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('حدّد موقع الصلاة'),
                  subtitle: const Text('أضف مواقيت الصلاة لملخص اليوم.'),
                  onTap: () => context.push('/worship/location'),
                ),
              ),
            DailyWorshipSummaryCard(
              userId: data.userId,
              showDetails: widget.showDetails,
              today: data.today,
              prayerStates: data.states,
            ),
          ],
        );
      },
    );
  }
}

class _HomeWorshipData {
  const _HomeWorshipData(
    this.userId,
    this.today,
    this.states,
    this.needsLocation,
  );
  final String userId;
  final DateTime today;
  final List<PrayerCompletionState> states;
  final bool needsLocation;
}
