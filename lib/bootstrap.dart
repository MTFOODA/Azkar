import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/config/supabase_configuration_error_page.dart';
import 'core/typography/arabic_font_loader.dart';
import 'core/typography/arabic_fonts.dart';
import 'core/utils/app_logger.dart';
import 'features/reminders/data/background_reminder_service.dart';

/// Registers font copyright notices in Flutter's license page.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final font in ArabicFonts.all) {
      yield LicenseEntryWithLineBreaks(<String>[
        'خطوط ذكر و صدقة',
      ], font.license);
    }
  });
}

Future<void> start() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) usePathUrlStrategy();
  // Only the standalone iOS preview accepts a locally packaged public client.
  if (const bool.fromEnvironment('IOS_PREVIEW')) {
    final config =
        jsonDecode(await rootBundle.loadString('assets/preview.json')) as Map;
    final key = config['SUPABASE_ANON_KEY'] as String?;
    if (key != null &&
        key.startsWith('sb_publishable_') &&
        AppConfig.isSupabasePublishableKey(key)) {
      AppConfig.supabaseAnonKey = key;
      AppConfig.supabaseUrl = config['SUPABASE_URL'] as String;
    } else if (kDebugMode && config.isEmpty) {
      AppConfig.forceDemoMode = true;
    }
  }

  if (AppConfig.shouldBlockForMissingSupabase(
    demoModeExplicitlyEnabled: AppConfig.forceDemoMode,
    hasSupabaseCredentials: AppConfig.hasSupabaseCredentials,
  )) {
    await ArabicFontLoader.ensureDefault();
    _registerFontLicenses();
    AppLogger.error(
      'Application startup blocked because required Supabase settings are missing: '
      '${AppConfig.missingSupabaseSettings.join(', ')}',
    );
    runApp(const SupabaseConfigurationErrorPage());
    return;
  }

  if (kReleaseMode &&
      (AppConfig.useDemoBackend || !AppConfig.hasPublicBaseUrl)) {
    throw StateError(
      'Release builds require SUPABASE_URL, SUPABASE_ANON_KEY, and a valid '
      'HTTPS PUBLIC_BASE_URL. Demo Mode is only available in debug/profile builds.',
    );
  }

  if (!AppConfig.useDemoBackend) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  } else {
    AppLogger.info('AZKAR is running with the offline demo backend.');
  }

  // يثبت الخطان قبل قياس صفحات المصحف والواجهة.
  await ArabicFontLoader.ensureAll([
    ArabicFonts.defaultFontId,
    ArabicFonts.ibmPlexSansArabic,
  ]);
  _registerFontLicenses();

  try {
    await BackgroundReminderService.initialize();
  } on Object catch (error, stackTrace) {
    AppLogger.warning(
      'Could not initialize background reminder maintenance.',
      error,
      stackTrace,
    );
  }
  runApp(const ProviderScope(child: AzkarApp()));
}
