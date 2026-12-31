import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/companion.dart';
import '../../core/providers/app_providers.dart';
import 'share_widgets.dart';

/// تبقى الصفحات العامة وصفحات الإهداء متاحة بروابطها القديمة.
const sections = <(String, String, IconData)>[
  ('/', 'الرئيسية', Icons.home_outlined),
  ('/dashboard', 'مواقع الصدقة الجارية', Icons.volunteer_activism_outlined),
  ('/quran', 'القرآن الكريم', Icons.menu_book_rounded),
  ('/quran/tafsir', 'التفسير', Icons.library_books_outlined),
  ('/adhkar', 'الأذكار والأدعية', Icons.auto_awesome_outlined),
  ('/tasbeeh', 'المسبحة', Icons.touch_app_outlined),
  ('/worship/ramadan', 'إمساكية رمضان', Icons.nights_stay_outlined),
  ('/qibla', 'اتجاه القبلة', Icons.explore_outlined),
  ('/progress', 'متابعة العبادة', Icons.bar_chart_rounded),
  ('/memorial-dua', 'الدعاء للمتوفى', Icons.favorite_border),
  (
    '/worship/notification-center',
    'الإشعارات',
    Icons.notifications_none_rounded,
  ),
  ('/worship', 'مواقيت الصلاة', Icons.mosque_outlined),
  ('/widgets/settings', 'إعدادات الودجت', Icons.widgets_outlined),
  ('/quran/program', 'ورد القرآن بعد الصلاة', Icons.book_outlined),
  ('/worship/reminders', 'إعدادات التذكير', Icons.alarm_outlined),
  ('/worship/location', 'الموقع والتوقيت', Icons.place_outlined),
  (
    '/worship/widget',
    'ودجت الصدقة الجارية',
    Icons.dashboard_customize_outlined,
  ),
  ('/hadith', 'الأحاديث', Icons.auto_stories_outlined),
  ('/videos', 'الفيديوهات', Icons.video_library_outlined),
  ('/dedications', 'الإهداءات', Icons.volunteer_activism_outlined),
  ('/azkar', 'الأذكار المنشورة', Icons.article_outlined),
  ('/dua', 'الأدعية المنشورة', Icons.favorite_outline),
  ('/sources', 'مصادر المحتوى', Icons.info_outline),
  ('/about-developer', 'عن المطور', Icons.code),
];

/// شريط ثابت في الشاشات العريضة وقائمة من اليمين على الهاتف.
class CompanionShell extends ConsumerWidget {
  const CompanionShell({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasonal = ref.watch(seasonalModeProvider);
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final path = GoRouterState.of(context).matchedLocation;
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    final signed = ref.watch(accountSessionProvider) != null;
    final admin = ref.watch(adminSessionProvider) != null;
    final title =
        sections.where((e) => e.$1 == path).firstOrNull?.$2 ??
        (path == '/quran/bookmarks' ? 'الإشارات المرجعية' : 'ذكر و صدقة');
    final account = admin
        ? '/admin/dashboard'
        : signed
        ? '/dashboard'
        : '/login';
    final drawer = Material(
      color: c.surface,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: c.primary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(30),
                  ),
                ),
                child: Icon(Icons.mosque_outlined, color: c.onPrimary),
              ),
              title: Text('ذكر و صدقة', style: theme.textTheme.headlineMedium),
              subtitle: const Text('رفيقك في العبادة'),
              onTap: () {
                if (!wide) Navigator.of(context).pop();
                context.go('/');
              },
            ),
            for (var i = 0; i < sections.length; i++) ...[
              if (i == 0 || i == 5 || i == 10)
                Padding(
                  padding: const EdgeInsets.only(top: 21, bottom: 8, right: 12),
                  child: Text(
                    i == 0
                        ? 'العبادة اليومية'
                        : i == 5
                        ? 'أدوات ومتابعة'
                        : 'المزيد',
                    style: theme.textTheme.labelMedium,
                  ),
                ),
              Material(
                animationDuration: Companion.motion(context, Companion.micro),
                color: path == sections[i].$1
                    ? c.primaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  dense: true,
                  minTileHeight: 47,
                  horizontalTitleGap: 12,
                  minLeadingWidth: 18,
                  leading: Icon(sections[i].$3, size: 19),
                  title: Text(sections[i].$2),
                  selected: path == sections[i].$1,
                  onTap: () {
                    if (!wide) Navigator.of(context).pop();
                    context.go(sections[i].$1);
                  },
                ),
              ),
              if (i == 9)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: ModeChoices(),
                ),
            ],
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(signed || admin ? 'لوحة التحكم' : 'تسجيل الدخول'),
              onTap: () {
                if (!wide) Navigator.of(context).pop();
                context.go(account);
              },
            ),
            if (signed || admin)
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('تسجيل الخروج'),
                onTap: () async {
                  if (admin) {
                    await ref.read(adminSessionProvider.notifier).signOut();
                  } else {
                    await ref.read(accountSessionProvider.notifier).signOut();
                  }
                  if (context.mounted) context.go('/');
                },
              ),
            const ShareWebsiteButton(compact: true),
          ],
        ),
      ),
    );
    Widget action(IconData icon, String hint, VoidCallback onTap) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: IconButton.outlined(
        style: IconButton.styleFrom(
          foregroundColor: c.onSurfaceVariant,
          side: BorderSide(color: c.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          minimumSize: const Size.square(44),
        ),
        icon: Icon(icon, size: 20),
        tooltip: hint,
        onPressed: onTap,
      ),
    );
    return Scaffold(
      drawer: wide
          ? null
          : Drawer(
              width: MediaQuery.sizeOf(context).width * .91,
              child: drawer,
            ),
      body: Row(
        children: [
          if (wide) SizedBox(width: 260, child: drawer),
          Expanded(
            child: Column(
              children: [
                Material(
                  color: c.surface,
                  child: SafeArea(
                    bottom: false,
                    child: Container(
                      height: 76,
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: c.outline)),
                      ),
                      padding: EdgeInsets.symmetric(horizontal: wide ? 30 : 14),
                      child: Row(
                        children: [
                          if (!wide)
                            Builder(
                              builder: (ctx) => action(
                                Icons.menu_rounded,
                                'فتح القائمة',
                                () => Scaffold.of(ctx).openDrawer(),
                              ),
                            ),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontSize: 18,
                                  ),
                                ),
                                if (wide)
                                  Text(
                                    'مساحتك اليومية للعبادة والسكينة',
                                    style: theme.textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          if (!signed && !admin && path == '/')
                            action(
                              Icons.login,
                              'تسجيل الدخول',
                              () => context.go('/login'),
                            ),
                          action(
                            seasonal
                                ? Icons.nights_stay_outlined
                                : theme.brightness == Brightness.dark
                                ? Icons.dark_mode_outlined
                                : Icons.light_mode_outlined,
                            'تبديل المظهر',
                            () {
                              ref
                                  .read(seasonalModeProvider.notifier)
                                  .set(false);
                              ref
                                  .read(themeModeProvider.notifier)
                                  .setMode(
                                    theme.brightness == Brightness.dark
                                        ? ThemeMode.light
                                        : ThemeMode.dark,
                                  );
                            },
                          ),
                          action(
                            Icons.notifications_none_rounded,
                            'الإشعارات',
                            () => context.go('/worship/notification-center'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: SafeArea(
                    top: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: switch (path) {
                            '/' => 1280,
                            '/quran' => 860,
                            '/qibla' || '/tasbeeh' => 680,
                            _ => 920,
                          },
                        ),
                        child: CompanionEntrance(
                          key: ValueKey(path),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
