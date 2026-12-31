import '../../content/widgets/quick_content_picker.dart';

import 'dart:math' as math;

import '../../../core/design/companion.dart';
import '../../worship/presentation/prayer_dashboard_page.dart';
import '../../../core/design/card_shape_geometry.dart';
import '../../../core/design/card_shape.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../ramadan/presentation/ramadan_page.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/app_palette.dart';
import '../../../core/design/azkar_brand.dart';
import '../../../core/providers/app_providers.dart';

import '../../../core/widgets/state_views.dart';
import '../../memorial/presentation/memorial_identity_card.dart';

import '../../home_widget/data/widget_layout_preferences.dart';
import 'home_daily_worship_section.dart';

import '../data/bismillah_loader.dart';

/// Shows only the signed-in account's own dedications, without memorial content.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountSessionProvider);
    final widgetLayout = ref.watch(inAppWidgetLayoutProvider);
    final pages = account == null
        ? null
        : ref.watch(ownedMemorialPagesProvider);
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width >= 800 ? 32 : 16,
          vertical: 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HomeHero(),
            const SizedBox(height: 14),
            Panel(
              padding: 4,
              color: Theme.of(context).colorScheme.primaryContainer,
              child: ListTile(
                key: const ValueKey('home-charity-sites'),
                minVerticalPadding: 12,
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  child: const Icon(Icons.volunteer_activism_rounded),
                ),
                title: Text(
                  account == null || (pages?.asData?.value.isEmpty ?? true)
                      ? 'أنشئ موقع صدقة جارية'
                      : 'مواقع الصدقة الجارية · ${Companion.digits(pages?.asData?.value.length ?? 0)}',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  account == null
                      ? 'سجّل الدخول لإنشاء موقع لكل من تحب ومشاركة رابطه'
                      : 'أنشئ موقعًا جديدًا للمتوفى أو أدر مواقعك وشارك روابطها',
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
                onTap: () => context.go('/dashboard'),
              ),
            ),
            const SizedBox(height: 20),
            PrayerDashboardPage(
              key: ValueKey(ref.watch(localUserIdProvider)),
              embedded: true,
            ),
            const SizedBox(height: 20),
            Panel(
              padding: 2,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  child: const Icon(Icons.explore_outlined),
                ),
                title: const Text('اتجاه القبلة'),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                onTap: () => context.push('/qibla'),
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, box) {
                final worship = widgetLayout.entries.firstWhere(
                  (e) => e.key == 'worship',
                );
                final wide = box.maxWidth >= 800 && worship.visible;
                final shortcuts = Column(
                  children: [
                    const _Today(),
                    const SizedBox(height: 16),
                    for (final entry in widgetLayout.entries.where(
                      (e) => e.visible && (!wide || e.key != 'worship'),
                    ))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: configuredHomeWidget(context, entry),
                      ),
                  ],
                );
                if (!wide) return shortcuts;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 11, child: shortcuts),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 9,
                      child: configuredHomeWidget(context, worship),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            if (pages != null)
              pages.when(
                loading: () => const LoadingView(),
                error: (error, stackTrace) => ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(ownedMemorialPagesProvider),
                ),
                data: (items) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final page in items.where(
                      (page) =>
                          page.ownerUserId == account!.id &&
                          (page.deceasedName?.trim().isNotEmpty ?? false),
                    )) ...[
                      MemorialIdentityCard(
                        key: ValueKey('home-dedication-${page.id}'),
                        page: page,
                      ),
                      const SizedBox(height: AppPalette.spaceMd),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: AppPalette.spaceXl),
            const Center(child: AzkarBrandLockup(markSize: 42)),
            const Center(child: Text('صدقة جارية نسأل الله قبولها')),
          ],
        ),
      ),
    );
  }
}

/// تعرض الرئيسية والمحرر نفس العنصر والبيانات والمساحة.
Widget configuredHomeWidget(
  BuildContext context,
  InAppWidgetPreference preference,
) {
  final details = preference.showDetails && preference.size != 'compact';
  final child = switch (preference.key) {
    'worship' => HomeDailyWorshipSection(showDetails: details),

    'ramadan' => Card(
      child: ListTile(
        leading: const Icon(Icons.nights_stay_rounded),
        title: const Text('رمضان والإمساكية'),
        subtitle: details
            ? const Text('مواعيد الإمساك والإفطار المحسوبة')
            : null,
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
        onTap: () => context.push('/worship/ramadan'),
      ),
    ),
    _ => const SizedBox.shrink(),
  };
  final baseTheme = Theme.of(context);
  if (preference.theme == 'system' &&
      preference.backgroundColor == 0 &&
      preference.opacity == 1 &&
      preference.size == 'standard' &&
      preference.textScale == 1 &&
      preference.key != 'ramadan') {
    return TickerMode(enabled: preference.animate, child: child);
  }
  final brightness = preference.theme == 'dark'
      ? Brightness.dark
      : preference.theme == 'light'
      ? Brightness.light
      : baseTheme.brightness;
  final maxWidth = switch (preference.size) {
    'compact' => 420.0,
    'expanded' => 1040.0,
    _ => 720.0,
  };
  final bg = preference.backgroundColor == 0
      ? Color(brightness == Brightness.dark ? 0xff102a23 : 0xffeff6ef)
      : Color(preference.backgroundColor);
  final sky = preference.key == 'ramadan' && preference.autoSky;
  final blended = Color.alphaBlend(
    (sky ? const Color(0xff102a23) : bg).withValues(alpha: preference.opacity),
    baseTheme.scaffoldBackgroundColor,
  );
  final dark = blended.computeLuminance() < .35;
  final fg = Color(dark ? 0xfff3f4f6 : 0xff102a23);
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xff246748),
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(onSurface: fg, onSurfaceVariant: fg);
  final text = baseTheme.textTheme.apply(bodyColor: fg, displayColor: fg);
  final pad = switch (preference.size) {
    'compact' => 8.0,
    'expanded' => 26.0,
    _ => 15.0,
  };
  return Align(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: preference.opacity,
              child: ClipPath(
                clipper: const AsymmetricCardClipper(CardShapeId.primary),
                child: ColoredBox(
                  color: bg,
                  child: CustomPaint(
                    foregroundPainter: const IslamicPatternPainter(
                      color: Color(0xff9ca3af),
                    ),
                    child: sky
                        ? RamadanHomeSky(animate: preference.animate)
                        : null,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _Outline(preference.opacity)),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: pad, horizontal: 16),
            child: Theme(
              data: baseTheme.copyWith(
                colorScheme: scheme,
                textTheme: text,
                cardTheme: const CardThemeData(
                  color: Colors.transparent,
                  shadowColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  shape: Border(),
                ),
                listTileTheme: ListTileThemeData(
                  textColor: fg,
                  iconColor: fg,
                  dense: preference.size == 'compact',
                ),
                iconTheme: IconThemeData(color: fg),
              ),
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(
                    MediaQuery.textScalerOf(context).scale(16) /
                        16 *
                        preference.textScale,
                  ),
                ),
                child: child,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// يطابق الإطار حدود سطح الودجت الأصلي.
class _Outline extends CustomPainter {
  const _Outline(this.alpha);
  final double alpha;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    CardShapeGeometry.buildPath(CardShapeId.primary, size),
    Paint()
      ..color = const Color(0xff1f3b33).withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2,
  );
  @override
  bool shouldRepaint(_Outline old) => alpha != old.alpha;
}

/// صورة القاهرة من نموذج التصميم مع نص البسملة المستخرج من المصحف المعتمد.
class HomeHero extends ConsumerWidget {
  const HomeHero({
    super.key,
    this.ramadan = false,
    this.caption,
    this.footer,
    this.animate = true,
  });
  final Widget? footer;
  final bool animate;
  final bool ramadan;
  final String? caption;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final festive = ramadan || ref.watch(seasonalModeProvider);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final now = DateTime.now();
    final hijri = ref.watch(homeHijriProvider);
    final date = [
      if (!ramadan && hijri != null) hijri,
      MaterialLocalizations.of(context).formatMediumDate(now),
    ].join('  ·  ');
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/branding/cairo-dawn.webp',
              fit: BoxFit.cover,
              alignment: const Alignment(-.65, 0),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0x190d221b),
                    Color(0x70223729),
                    Color(0xf719392d),
                  ],
                  stops: [0, .35, 1],
                ),
              ),
            ),
          ),
          const Positioned(
            right: -14,
            top: -12,
            child: CustomPaint(
              size: Size.square(189),
              painter: Rosette(Color(0x49e7c48a)),
            ),
          ),
          Positioned.fill(
            child: Container(
              margin: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0x77e7c48a)),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          if (festive)
            Positioned(
              left: 18,
              top: 0,
              child: TickerMode(enabled: animate, child: const _Lanterns()),
            ),
          Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: wide ? 286 : 270),
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 44 : 24,
              vertical: 30,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      color: Color(0xffffe4ad),
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        Companion.digits(date),
                        style: const TextStyle(
                          color: Color(0xffffe4ad),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    festive ? 'رمضان كريم' : 'السلام عليكم ورحمة الله',
                    style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'Amiri',
                      fontWeight: FontWeight.bold,
                      fontSize: wide ? 55 : 38,
                      height: 1.55,
                    ),
                  ),
                ),
                Text(
                  caption ??
                      (festive
                          ? 'رمضان في القاهرة، نورٌ في الشوارع وسكينةٌ في القلب.'
                          : 'لحظات من السكينة، وخطوات صغيرة إلى الله.'),
                  style: const TextStyle(
                    color: Color(0xfff5f1e5),
                    fontSize: 16,
                    shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                  ),
                ),
                const SizedBox(height: 17),
                footer ??
                    FutureBuilder<String>(
                      future: BismillahLoader.load(),
                      builder: (context, snapshot) => Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          border: Border.symmetric(
                            horizontal: BorderSide(
                              color: const Color(0x66e7c48a),
                            ),
                          ),
                        ),
                        child: Text(
                          snapshot.data ?? '',
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            color: Color(0xffffe5b6),
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          if (festive)
            const Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: CustomPaint(
                size: Size(double.infinity, 18),
                painter: _Trim(),
              ),
            ),
        ],
      ),
    );
  }
}

/// الحركة معزولة عن إعادة بناء المواقيت وتتوقف مع إعداد تقليل الحركة.
class _Lanterns extends StatefulWidget {
  const _Lanterns();
  @override
  State<_Lanterns> createState() => _LanternState();
}

class _LanternState extends State<_Lanterns>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.stop();
    } else if (!motion.isAnimating) {
      motion.repeat();
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: motion,
    builder: (context, _) => Transform.rotate(
      alignment: Alignment.topCenter,
      angle: .06 * math.sin(2 * math.pi * motion.value),
      child: const CustomPaint(size: Size(95, 120), painter: _LanternArt()),
    ),
  );
}

class _LanternArt extends CustomPainter {
  const _LanternArt();
  @override
  void paint(Canvas c, Size size) {
    for (final x in [20.0, 70.0]) {
      final h = x == 20 ? 30.0 : 54.0;
      final p = Paint()..color = const Color(0xffe3ae60);
      c.drawLine(Offset(x, 0), Offset(x, h), p);
      c.drawCircle(
        Offset(x, h + 22),
        24,
        p..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
      p
        ..maskFilter = null
        ..color = const Color(0xff946029);
      c.drawPath(
        Path()
          ..moveTo(x, h)
          ..lineTo(x + 14, h + 12)
          ..lineTo(x + 7, h + 40)
          ..lineTo(x, h + 48)
          ..lineTo(x - 7, h + 40)
          ..lineTo(x - 14, h + 12)
          ..close(),
        p,
      );
      c.drawPath(
        Path()
          ..moveTo(x - 8, h + 14)
          ..lineTo(x + 8, h + 14)
          ..lineTo(x + 4, h + 37)
          ..lineTo(x - 4, h + 37)
          ..close(),
        p..color = const Color(0xffffedb7),
      );
    }
  }

  @override
  bool shouldRepaint(_LanternArt old) => false;
}

class _Trim extends CustomPainter {
  const _Trim();
  @override
  void paint(Canvas c, Size s) {
    for (int i = 0; i < s.width + 20; i += 20) {
      c.drawPath(
        Path()
          ..moveTo(i - 10.0, 9)
          ..lineTo(i + 0.0, 0)
          ..lineTo(i + 10.0, 9)
          ..lineTo(i + 0.0, 18)
          ..close(),
        Paint()
          ..color = Color(
            [0xffce9144, 0xff962e20, 0xffe7c48a, 0xff387569][(i ~/ 20) % 4],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_Trim old) => false;
}

/// روابط الورد تستخدم نفس الصفحات ومخازن التقدم.
class _Today extends StatelessWidget {
  const _Today();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel(
      child: Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.auto_awesome_outlined, color: c.primary),
            title: const Text('وردك اليومي'),
            subtitle: const Text('خطوات صغيرة، وبداية جديدة كل يوم'),
          ),
          LayoutBuilder(
            builder: (ctx, box) {
              final width = box.maxWidth >= 430
                  ? (box.maxWidth - 10) / 2
                  : box.maxWidth;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in [
                    (
                      'أذكار الصباح',
                      '/adhkar?group=morning',
                      Icons.wb_sunny_outlined,
                    ),
                    (
                      'أذكار المساء',
                      '/adhkar?group=evening',
                      Icons.dark_mode_outlined,
                    ),
                    ('دعاء اليوم', '/adhkar?group=dua', Icons.favorite_border),
                    (
                      'الدعاء للمتوفى',
                      '/memorial-dua',
                      Icons.volunteer_activism_outlined,
                    ),
                    ('القرآن الكريم', '/quran', Icons.menu_book_outlined),
                    ('المسبحة', '/tasbeeh', Icons.touch_app_outlined),
                    (
                      'المكتبة الإسلامية',
                      'library',
                      Icons.local_library_outlined,
                    ),
                  ])
                    SizedBox(
                      width: width,
                      child: CompanionPress(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        onTap: () => item.$2 == 'library'
                            ? showReligiousLibrary(context)
                            : context.push(item.$2),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(item.$3, size: 19),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  item.$1,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 15,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
