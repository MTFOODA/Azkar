import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/app_providers.dart';

/// يحفظ المظهر الموسمي مستقلاً عن بيانات الحساب ومظهر لوحة الإدارة.
class SeasonalMode extends Notifier<bool> {
  int _revision = 0;
  @override
  bool build() {
    _restore();
    return false;
  }

  Future<void> _restore() async {
    final value =
        (await SharedPreferences.getInstance()).getBool('ui.ramadan') ?? false;
    if (ref.mounted && _revision == 0) state = value;
  }

  Future<void> set(bool value) async {
    _revision++;
    state = value;
    await (await SharedPreferences.getInstance()).setBool('ui.ramadan', value);
  }
}

final seasonalModeProvider = NotifierProvider<SeasonalMode, bool>(
  SeasonalMode.new,
);

/// الألوان والخطوط المشتركة بين صفحات الرفيق، مأخوذة من المظهر الحي.
abstract final class Companion {
  static const duration = Duration(milliseconds: 320);
  static const micro = Duration(milliseconds: 170);
  static Duration motion(BuildContext context, [Duration value = duration]) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
  static ThemeData theme(ThemeData base, bool seasonal) {
    if (seasonal && base.brightness == Brightness.dark) {
      base = ThemeData.light(useMaterial3: true);
    }
    final dark = base.brightness == Brightness.dark;
    Color c(int light, int night, int festive) => Color(
      seasonal
          ? festive
          : dark
          ? night
          : light,
    );
    final panel = c(0xfffffdf7, 0xff1d2c27, 0xfffff9ed);
    final page = c(0xfff5f2e9, 0xff131e1c, 0xfff5ecdf);
    final ink = c(0xff243b2e, 0xfff5f2e7, 0xff263b32);
    final muted = c(0xff555e51, 0xffc0cbbd, 0xff595c4a);
    final sage = c(0xff285743, 0xffafd1b7, 0xff27574b);
    final gold = c(0xff775624, 0xffeac78b, 0xff77511e);
    final line = c(0xffe4decd, 0xff3a4a40, 0xffe8d9bd);
    final soft = c(0xffe9efe4, 0xff273e34, 0xffe6eee3);
    final sand = c(0xfff4ebd7, 0xff41382a, 0xfff4e5c9);
    final scheme = base.colorScheme.copyWith(
      primary: sage,
      onPrimary: c(0xfffffdf4, 0xff14271d, 0xfffffaf0),
      surface: panel,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: line,
      outlineVariant: line,
      primaryContainer: soft,
      onPrimaryContainer: ink,
      secondary: gold,
      secondaryContainer: sand,
      onSecondaryContainer: gold,
      surfaceContainerLowest: panel,
      surfaceContainer: panel,
      surfaceContainerHigh: soft,
      surfaceContainerLow: page,
      surfaceTint: Colors.transparent,
      onSecondary: c(0xfffffdf4, 0xff342613, 0xfffffaf0),
      inverseSurface: ink,
      onInverseSurface: panel,
      inversePrimary: soft,
      surfaceContainerHighest: soft,
    );
    final t = ThemeData(
      brightness: base.brightness,
      fontFamily: 'IBMPlexSansArabic',
    ).textTheme.apply(bodyColor: ink, displayColor: ink);
    final text = t.copyWith(
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: ink,
        fontFamily: 'IBMPlexSansArabic',
      ),
      titleMedium: t.titleMedium!.copyWith(fontWeight: FontWeight.w700),
      headlineMedium: t.headlineMedium!.copyWith(
        fontWeight: FontWeight.bold,
        color: sage,
        fontFamily: 'Amiri',
      ),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: line),
    );
    return base.copyWith(
      hoverColor: sage.withValues(alpha: .075),
      highlightColor: sage.withValues(alpha: .09),
      splashColor: sage.withValues(alpha: .12),
      focusColor: sage.withValues(alpha: .13),
      disabledColor: muted.withValues(alpha: .55),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: sage,
        selectionColor: sage.withValues(alpha: .23),
        selectionHandleColor: sage,
      ),
      scaffoldBackgroundColor: page,
      drawerTheme: DrawerThemeData(
        backgroundColor: panel,
        surfaceTintColor: Colors.transparent,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: text.bodySmall?.copyWith(color: panel),
        waitDuration: const Duration(milliseconds: 380),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: panel,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        textStyle: text.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: panel),
        actionTextColor: soft,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: sage,
        linearTrackColor: soft,
        circularTrackColor: soft,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: panel,
        selectedColor: soft,
        checkmarkColor: sage,
        labelStyle: text.labelLarge,
        side: BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: sage,
        unselectedLabelColor: muted,
        indicatorColor: sage,
        dividerColor: line,
        labelStyle: text.titleMedium,
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: sage,
        collapsedIconColor: muted,
        textColor: sage,
        collapsedTextColor: ink,
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? line
              : states.contains(WidgetState.selected)
              ? sage
              : soft,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? scheme.onPrimary : muted,
        ),
        trackOutlineColor: WidgetStatePropertyAll(line),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: sage,
          disabledForegroundColor: muted.withValues(alpha: .45),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: sage,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      canvasColor: panel,
      colorScheme: scheme,
      textTheme: text,
      primaryTextTheme: text,
      cardColor: panel,
      appBarTheme: AppBarThemeData(
        backgroundColor: panel,
        foregroundColor: ink,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
      ),
      dividerColor: line,
      dividerTheme: DividerThemeData(color: line, space: 1),
      cardTheme: CardThemeData(
        color: panel,
        elevation: 0,
        shape: shape,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 5),
      ),
      iconTheme: IconThemeData(color: sage, size: 21),
      listTileTheme: ListTileThemeData(
        iconColor: sage,
        textColor: ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: panel,
        labelStyle: text.bodyMedium?.copyWith(color: muted),
        hintStyle: text.bodyMedium?.copyWith(color: muted),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: sage, width: 1.6),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: line),
          borderRadius: BorderRadius.circular(12),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: sage,
          minimumSize: const Size(42, 44),
          side: BorderSide(color: line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(backgroundColor: panel, shape: shape),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: panel,
        showDragHandle: true,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: sage,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(44, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  static String digits(Object value) => value.toString().replaceAllMapped(
    RegExp('[0-9]'),
    (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
  );
}

/// زخرفة هندسية من المربعات المتداخلة كما في رؤوس أقسام النموذج.
class Rosette extends CustomPainter {
  const Rosette(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 1;
    canvas.translate(size.width / 2, size.height / 2);
    for (var i = 0; i < 10; i++) {
      canvas.rotate(math.pi / 4);
      final w = size.shortestSide * (1 - .093 * i);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: w, height: w),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(Rosette old) => old.color != color;
}

/// سطح موحّد يتعامل مع حجم المحتوى وتكبير خط النظام.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 16, this.color});
  final Widget child;
  final double padding;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: c.outline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x093c3017),
            offset: Offset(0, 5),
            blurRadius: 20,
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class CompanionHeading extends StatelessWidget {
  const CompanionHeading(this.title, this.subtitle, this.icon, {super.key});
  final String title, subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            Panel(
              color: c.primaryContainer,
              padding: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 17),
                      const SizedBox(width: 7),
                      Text(
                        'رفيقك في العبادة',
                        style: TextStyle(color: c.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontSize: 28),
                  ),
                  Text(subtitle, style: TextStyle(color: c.onSurfaceVariant)),
                ],
              ),
            ),
            Positioned(
              left: 16,
              top: 36,
              child: CustomPaint(
                size: const Size.square(150),
                painter: Rosette(c.primary.withValues(alpha: .10)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// يستعمل الرأس زرّ المظهر نفسه وتبقى الخيارات الثلاثة متاحة من القائمة.
class ModeChoices extends ConsumerWidget {
  const ModeChoices({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(seasonalModeProvider)
        ? 2
        : Theme.of(context).brightness == Brightness.dark
        ? 1
        : 0;
    return SegmentedButton<int>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: 0, label: Text('فاتح')),
        ButtonSegment(value: 1, label: Text('داكن')),
        ButtonSegment(value: 2, label: Text('رمضان')),
      ],
      selected: {index},
      onSelectionChanged: (s) {
        ref.read(seasonalModeProvider.notifier).set(s.first == 2);
        ref
            .read(themeModeProvider.notifier)
            .setMode(s.first == 1 ? ThemeMode.dark : ThemeMode.light);
      },
    );
  }
}

/// ثيم موحّد للصفحات العامة والنوافذ المنبثقة في الملاح نفسه.
class CompanionSurface extends ConsumerWidget {
  const CompanionSurface({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasonal = ref.watch(seasonalModeProvider);
    return AnimatedTheme(
      data: Companion.theme(Theme.of(context), seasonal),
      duration: Companion.motion(context),
      curve: Curves.easeOutCubic,
      child: child,
    );
  }
}

/// يحفظ حالة الصفحة ومكان التمرير عند تغيير المظهر.
class CompanionEntrance extends StatelessWidget {
  const CompanionEntrance({super.key, required this.child, this.distance = 12});
  final Widget child;
  final double distance;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Companion.motion(context),
    curve: Curves.easeOutCubic,
    builder: (context, t, content) => Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, distance * (1 - t)),
        child: content,
      ),
    ),
    child: child,
  );
}

/// يتفاعل مع الفأرة ولوحة المفاتيح واللمس بنفس الزر الدلالي.
class CompanionPress extends StatefulWidget {
  const CompanionPress({
    super.key,
    required this.child,
    required this.onTap,
    this.color,
    this.radius = 14,
    this.selected = false,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  final bool selected;
  @override
  State<CompanionPress> createState() => _PressState();
}

class _PressState extends State<CompanionPress> {
  bool hover = false, held = false, focus = false;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final duration = Companion.motion(context, Companion.micro);
    final active = widget.onTap != null;
    return Semantics(
      selected: widget.selected,
      button: true,
      enabled: active,
      child: AnimatedScale(
        duration: duration,
        curve: Curves.easeOut,
        scale: active && held ? 0.969 : 1,
        child: Material(
          animationDuration: duration,
          color: widget.color ?? c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(widget.radius),
            side: BorderSide(
              color: focus || widget.selected
                  ? c.primary
                  : hover
                  ? c.primary.withValues(alpha: .52)
                  : c.outline,
              width: focus ? 2 : 1,
            ),
          ),
          elevation: hover && !held && active ? 2 : 0,
          shadowColor: c.primary.withValues(alpha: .18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onHover: (v) => setState(() => hover = v),
            onHighlightChanged: (v) => setState(() => held = v),
            onFocusChange: (v) => setState(() => focus = v),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
