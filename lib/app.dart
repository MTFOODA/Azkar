import 'features/home_widget/data/widget_snapshot_refresh.dart';

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/design/app_theme.dart';
import 'core/providers/app_providers.dart';
import 'core/routing/app_router.dart';
import 'core/utils/app_logger.dart';
import 'features/notifications/data/local_notification_service.dart';
import 'features/notifications/data/notification_history_store.dart';
import 'features/notifications/domain/local_notification.dart';
import 'features/reminders/domain/reminder_preferences.dart';

/// Root application widget. Arabic RTL is the default everywhere, while the
/// router keeps public and administrative navigation independent.
class AzkarApp extends ConsumerStatefulWidget {
  const AzkarApp({super.key});

  @override
  ConsumerState<AzkarApp> createState() => _AzkarAppState();
}

class _AzkarAppState extends ConsumerState<AzkarApp>
    with WidgetsBindingObserver {
  late final ProviderSubscription<User?> _accountSubscription;
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<NotificationActionEvent>?
  _notificationNavigationSubscription;
  final Map<String, Future<void>> _syncInFlight = <String, Future<void>>{};
  final Map<String, DateTime> _lastSyncAt = <String, DateTime>{};
  final Set<String> _syncAgain = <String>{};
  bool? _hasConnectivity;
  StreamSubscription<Position>? _positionSubscription;
  Future<void>? _locationRefresh;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final bridge = ref.read(nativeWidgetBridgeProvider);
    if (bridge.isSupported) {
      bridge.channel.setMethodCallHandler((call) async {
        if (mounted &&
            call.method == 'widgetAction' &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          await ref.read(widgetSnapshotRefreshProvider).refresh();
        }
      });
    }
    unawaited(_setForeground(true));
    final completionCoordinator = ref.read(
      prayerCompletionNotificationCoordinatorProvider,
    )..start();
    final tasbeehOutboxCoordinator = ref.read(tasbeehOutboxCoordinatorProvider)
      ..start();
    final notificationService = ref.read(localNotificationServiceProvider);
    _notificationNavigationSubscription = notificationService.actions.listen((
      event,
    ) {
      final userId = ref.read(localUserIdProvider);
      if (event.accountFingerprint !=
          LocalNotificationService.accountFingerprint(userId)) {
        return;
      }
      unawaited(NotificationHistoryStore.record(userId, event));
      if (event.actionId != null) return;
      final key = event.stableKey;
      final prayer = RegExp(r'^quran-prayer:v1:(fajr|dhuhr|asr|maghrib|isha):')
          .firstMatch(key)
          ?.group(1);
      final session = key.contains(':quran-morning:')
          ? 'morning'
          : key.contains(':quran-evening:')
          ? 'evening'
          : prayer;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(localUserIdProvider) == userId) {
          ref
              .read(routerProvider)
              .go(
                session == null ? '/worship' : '/quran/program?prayer=$session',
              );
        }
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
    final account = ref.read(accountSessionProvider);
    unawaited(_selectRemembranceAccount(account?.id));
    notificationService.setActiveAccount(ref.read(localUserIdProvider));
    if (notificationService.isSupported) {
      unawaited(_initializeNotifications(notificationService));
    }
    // يحافظ الضيف على مواقيته وتنبيهاته المحلية عند إعادة التشغيل.
    if (account == null && notificationService.isSupported) {
      unawaited(
        _reconcileReminderSchedules(ref.read(localUserIdProvider), 'guest'),
      );
    }
    if (account != null) {
      unawaited(_refreshDeviceLocation(account.id));
      unawaited(_syncPreferences(account.id, 'login', force: true));
      unawaited(completionCoordinator.reconcilePendingSchedules(account.id));
      unawaited(tasbeehOutboxCoordinator.reconcilePending(account.id));
      unawaited(_reconcileReminderSchedules(account.id, 'startup'));
    }
    _accountSubscription = ref.listenManual<User?>(
      accountSessionProvider,
      (previous, next) => _accountChanged(previous, next),
    );
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _connectivityChanged,
      onError: (Object error, StackTrace stackTrace) {
        AppLogger.error(
          'Could not observe connectivity changes for reminder sync.',
          error,
          stackTrace,
        );
      },
    );
    unawaited(_readInitialConnectivity());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(
      _setForeground(
        state == AppLifecycleState.resumed ||
            state == AppLifecycleState.inactive,
      ),
    );
    if (state != AppLifecycleState.resumed) {
      unawaited(_positionSubscription?.cancel());
      _positionSubscription = null;
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(widgetSnapshotRefreshProvider).refresh());
      final userId = ref.read(accountSessionProvider)?.id;
      if (userId != null) {
        unawaited(_refreshDeviceLocation(userId));
        unawaited(_syncPreferences(userId, 'resume'));
        unawaited(
          ref
              .read(prayerCompletionNotificationCoordinatorProvider)
              .reconcilePendingSchedules(userId),
        );
        unawaited(
          ref.read(tasbeehOutboxCoordinatorProvider).reconcilePending(userId),
        );
        unawaited(_reconcileReminderSchedules(userId, 'resume'));
      }
    }
  }

  @override
  void dispose() {
    final bridge = ref.read(nativeWidgetBridgeProvider);
    if (bridge.isSupported) bridge.channel.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    _accountSubscription.close();
    unawaited(_connectivitySubscription?.cancel());
    unawaited(_notificationNavigationSubscription?.cancel());
    unawaited(_positionSubscription?.cancel());
    super.dispose();
  }

  Future<void> _initializeNotifications(
    LocalNotificationService service,
  ) async {
    try {
      await service.initialize();
      if (mounted) {
        await service.cancelInactiveNativeSchedules(
          ref.read(localUserIdProvider),
        );
      }
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Could not initialize local notifications.',
        error,
        stackTrace,
      );
    }
  }

  void _accountChanged(User? previous, User? next) {
    if (previous?.id == next?.id) return;
    unawaited(_selectRemembranceAccount(next?.id));
    unawaited(_positionSubscription?.cancel());
    _positionSubscription = null;
    unawaited(_clearHomeWidget());
    final notificationService = ref.read(localNotificationServiceProvider);
    notificationService.setActiveAccount(ref.read(localUserIdProvider));
    final previousId = previous?.id;
    if (previousId != null) {
      unawaited(
        _cancelPreviousAccountNotifications(notificationService, previousId),
      );
    }
    if (next != null) {
      unawaited(_refreshDeviceLocation(next.id));
      unawaited(_syncPreferences(next.id, 'login', force: true));
      unawaited(
        ref
            .read(prayerCompletionNotificationCoordinatorProvider)
            .reconcilePendingSchedules(next.id),
      );
      unawaited(
        ref.read(tasbeehOutboxCoordinatorProvider).reconcilePending(next.id),
      );
      unawaited(_reconcileReminderSchedules(next.id, 'login'));
    }
  }

  Future<void> _cancelPreviousAccountNotifications(
    LocalNotificationService service,
    String accountId,
  ) async {
    try {
      await service.cancelAccount(accountId);
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Could not cancel notifications for the previous account.',
        error,
        stackTrace,
      );
    }
  }

  Future<void> _selectRemembranceAccount(String? userId) async {
    try {
      await ref.read(remembranceWidgetServiceProvider).selectAccount(userId);
      if (mounted &&
          userId != null &&
          ref.read(accountSessionProvider)?.id == userId) {
        await ref.read(remembranceWidgetServiceProvider).refresh(userId);
      }
    } on Object catch (error, stackTrace) {
      AppLogger.warning(
        'Could not select the home-widget account.',
        error,
        stackTrace,
      );
    }
  }

  Future<void> _clearHomeWidget() async {
    try {
      await Future.wait([
        ref.read(backgroundReminderServiceProvider).clear(),
        ref.read(prayerHomeWidgetServiceProvider).clear(),
      ]);
    } on Object catch (error, stackTrace) {
      AppLogger.warning('Could not clear the home widget.', error, stackTrace);
    }
  }

  Future<void> _setForeground(bool active) async {
    try {
      await ref.read(backgroundReminderServiceProvider).setForeground(active);
    } on Object catch (error) {
      AppLogger.warning('Could not update background-task state.', error);
    }
  }

  Future<void> _refreshDeviceLocation(String userId) =>
      _locationRefresh ??= _performLocationRefresh(userId)
          .whenComplete(() => _locationRefresh = null);

  Future<void> _performLocationRefresh(String userId) async {
    try {
      final service = ref.read(automaticPrayerLocationServiceProvider);
      if (await service.refresh(userId)) {
        await _reconcileReminderSchedules(userId, 'location');
      }
      if (!mounted || ref.read(accountSessionProvider)?.id != userId) return;
      final permission = await Geolocator.checkPermission();
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          ref.read(accountSessionProvider)?.id != userId) {
        return;
      }
      if (_positionSubscription == null &&
          (permission == LocationPermission.whileInUse ||
              permission == LocationPermission.always)) {
        _positionSubscription =
            Geolocator.getPositionStream(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.low,
                distanceFilter: 2000,
              ),
            ).listen(
              (position) async {
                final active = ref.read(accountSessionProvider)?.id;
                if (active != null &&
                    await service.savePosition(active, position)) {
                  await _reconcileReminderSchedules(active, 'location-change');
                }
              },
              onError: (Object error) {
                AppLogger.warning('Location updates are unavailable.', error);
              },
            );
      }
    } on Object catch (error, stackTrace) {
      AppLogger.warning(
        'Could not refresh the authorized prayer location.',
        error,
        stackTrace,
      );
    }
  }

  Future<void> _syncPreferences(
    String userId,
    String trigger, {
    bool force = false,
  }) async {
    if (!mounted || ref.read(accountSessionProvider)?.id != userId) return;
    final existing = _syncInFlight[userId];
    if (existing != null) {
      if (force) _syncAgain.add(userId);
      await existing;
      if (_syncAgain.remove(userId)) {
        await _syncPreferences(userId, trigger, force: true);
      }
      return;
    }
    final now = DateTime.now();
    final lastSyncAt = _lastSyncAt[userId];
    if (!force &&
        lastSyncAt != null &&
        now.difference(lastSyncAt) < const Duration(seconds: 2)) {
      return;
    }
    _lastSyncAt[userId] = now;
    final operation = _performPreferenceSync(userId, trigger);
    _syncInFlight[userId] = operation;
    try {
      await operation;
    } finally {
      if (identical(_syncInFlight[userId], operation)) {
        _syncInFlight.remove(userId);
      }
    }
  }

  Future<void> _performPreferenceSync(String userId, String trigger) async {
    try {
      final result = await ref
          .read(reminderPreferencesSyncServiceProvider)
          .sync(userId);
      if (result.status == ReminderSyncStatus.conflict) {
        AppLogger.warning(
          'Reminder preferences need explicit conflict resolution after $trigger.',
        );
      }
      await _reconcileReminderSchedules(userId, 'preference-sync');
      await ref.read(remembranceWidgetServiceProvider).refresh(userId);
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Reminder preference sync failed after $trigger.',
        error,
        stackTrace,
      );
    }
  }

  Future<void> _readInitialConnectivity() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _hasConnectivity ??= _isConnected(results);
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Could not read initial connectivity for reminder sync.',
        error,
        stackTrace,
      );
    }
  }

  void _connectivityChanged(List<ConnectivityResult> results) {
    final connected = _isConnected(results);
    final restored = connected && _hasConnectivity != true;
    _hasConnectivity = connected;
    if (!restored) return;
    final userId = ref.read(accountSessionProvider)?.id;
    if (userId != null) {
      unawaited(_syncPreferences(userId, 'connectivity', force: true));
      unawaited(
        ref
            .read(prayerCompletionNotificationCoordinatorProvider)
            .reconcilePendingSchedules(userId),
      );
      unawaited(
        ref.read(tasbeehOutboxCoordinatorProvider).reconcilePending(userId),
      );
      unawaited(_reconcileReminderSchedules(userId, 'connectivity'));
    }
  }

  Future<void> _reconcileReminderSchedules(
    String userId,
    String trigger,
  ) async {
    if (!mounted || ref.read(localUserIdProvider) != userId) return;
    try {
      final result = await ref
          .read(localReminderSchedulingEngineProvider)
          .reconcile(userId);
      if (result.skippedForCapacity > 0) {
        AppLogger.warning(
          'Reminder schedule capacity was reached after $trigger; '
          '${result.skippedForCapacity} later reminders were deferred.',
        );
      }
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Could not reconcile local reminder schedules after $trigger.',
        error,
        stackTrace,
      );
    }
  }

  bool _isConnected(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(themeSettingsProvider);
    final mode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: AppConfig.siteTitle,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: AppTheme.light(settings),
      darkTheme: AppTheme.dark(settings),
      themeMode: mode,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
