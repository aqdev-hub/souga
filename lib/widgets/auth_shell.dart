// lib/widgets/auth_shell.dart
//
// الهيكل المشترك لشاشات الدخول / إنشاء الحساب / نسيت كلمة المرور / تأكيد البريد.
// الهوية (مرسومة برمجياً بالكامل في auth_art.dart، بلا صور سوى الشعار):
//   هيدر حرير + شريط ذهبي معدني + حقيبة وعربة + شعار → بطاقة داكنة بحدّ ذهبي رفيع تتداخل مع الهيدر
//   → (اختياري) زخرفة سفلية خلف الفوتر تمتد خلف شريط التنقل (edge-to-edge).
//   الوضع الداكن: قرمزي + أسود   الوضع الفاتح: سماوي + أبيض   (عبر context.colors)
//
// ✅ مرونة الشاشة: عند [bottomWave] (شاشة الدخول) يحسب الهيكل المساحة المتاحة للبطاقة ويمرّر
// معامل ضغط رأسي [AuthMetrics.k] (0.62…1.0) فتتقلّص المسافات الرأسية على الشاشات القصيرة
// ويظهر الفوتر كاملاً دون سحب. إن لم تكفِ المساحة بعد أدنى معامل يبقى التمرير حلاً أخيراً.
//
// الاستخدام:
//   AuthShell(title: 'مرحباً', child: ...)                       // يمرَّر في ScrollView
//   AuthShell(compact: true, scrollable: false, child: ...)      // المحتوى يملأ الباقي (مثل التبويبات)

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/app_colors.dart';
import 'auth_art.dart';

bool _isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

/// ألوان الذهب المعدني للحدود (ثابتة في الثيمين كما في auth_art.dart).
const _goldA = Color(0xFFF3CC83);
const _goldB = Color(0xFFD9A24A);
const _goldC = Color(0xFFE3AE58);

// ── ثوابت التخطيط التقديرية لبطاقة الدخول (dp عند معامل ضغط 1.0) ───────────────
// ⚠️ تقديرات من لقطة الشاشة (لا يوجد Flutter في بيئة التطوير): الجزء الثابت = النصوص
// والأزرار النصية، والجزء القابل للضغط = الحشوات والفراغات وارتفاع الحقول/الأزرار.
const double _kCardFixedH = 240.0;
const double _kCardScalableH = 284.0;
const double _kMinK = 0.62;
/// فراغ إضافي فوق زخرفة الفوتر لسطر "ليس لديك حساب؟" (يتداخل مع قمة الزخرفة كما في المرجع).
const double _kLinkExtra = 25.0;

// ════════════════════════════════════════════════════════════════════════════
//  معامل الضغط الرأسي (0.62 … 1.0) يمرَّر لمحتوى البطاقة
// ════════════════════════════════════════════════════════════════════════════
class AuthMetrics extends InheritedWidget {
  final double k;
  const AuthMetrics({super.key, required this.k, required super.child});

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthMetrics>()?.k ?? 1.0;

  @override
  bool updateShouldNotify(AuthMetrics old) => old.k != k;
}

/// فراغ رأسي يتقلّص مع [AuthMetrics.k] — يُستخدم بدل SizedBox(height) داخل بطاقة الدخول.
class AuthGap extends StatelessWidget {
  final double height;
  const AuthGap(this.height, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(height: height * AuthMetrics.of(context));
}

/// لون الروابط/الأيقونات الوردية-القرمزية المشبعة، مشتق من لون الثيم الأساسي (بلا لون ثابت).
Color authLinkColor(BuildContext context) {
  final hsl = HSLColor.fromColor(context.colors.primary);
  return hsl
      .withSaturation(1.0)
      .withLightness((hsl.lightness + 0.03).clamp(0.0, 1.0).toDouble())
      .withHue((hsl.hue - 7) % 360)
      .toColor();
}

// ════════════════════════════════════════════════════════════════════════════
class AuthShell extends StatefulWidget {
  final Widget child;
  final bool compact;          // هيدر أصغر للشاشات الداخلية
  final bool scrollable;       // false = المحتوى يملأ المساحة (للتبويبات ذات التمرير الداخلي)
  final String? title;         // عنوان الهيدر (الافتراضي: سوجا)
  final String? subtitle;
  final bool showBack;
  final VoidCallback? onBack;
  final Widget? headerAction;  // زر في زاوية الهيدر (مثل "خروج")
  final Widget? footer;        // سطر الفوتر (أمام الزخرفة السفلية)
  final bool bottomWave;       // الزخرفة السفلية

  const AuthShell({
    super.key,
    required this.child,
    this.compact = false,
    this.scrollable = true,
    this.title,
    this.subtitle,
    this.showBack = false,
    this.onBack,
    this.headerAction,
    this.footer,
    this.bottomWave = false,
  });

  @override
  State<AuthShell> createState() => _AuthShellState();
}

class _AuthShellState extends State<AuthShell> {
  @override
  void initState() {
    super.initState();
    // edge-to-edge: الزخرفة تمتد خلف شريطي الحالة والتنقل
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = _isDark(context);
    final mq = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: dark ? const Color(0xFF080509) : c.background,
      resizeToAvoidBottomInset: true,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
          systemNavigationBarContrastEnforced: false,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: LayoutBuilder(builder: (context, cons) {
                final w = cons.maxWidth;
                final s = w / kArtW;                       // وحدة → dp
                final cardMargin = math.max(12.0, w * 0.0376);
                final top = mq.padding.top;

                // ── الهيدر ─────────────────────────────────────────────────
                final double headerH;
                final double logoTop, logoD;
                if (widget.compact) {
                  logoD = 104 * s;
                  logoTop = math.max(70 * s, top + 8);
                  final titleTop = logoTop + logoD + 6 * s;
                  headerH = titleTop + 82 * s + 10 * s;
                } else {
                  logoD = 224 * s;                         // قطر حلقة الشعار في المرجع ≈ 223 وحدة
                  logoTop = 118 * s;
                  headerH = 545 * s;                       // قمة البطاقة ≈ 29.1% من ارتفاع التصميم
                }
                final header = _AuthHeader(
                  width: w, height: headerH, s: s, compact: widget.compact, dark: dark,
                  logoTop: logoTop, logoD: logoD,
                  title: widget.title ?? 'سوجا',
                  subtitle: widget.subtitle ?? (widget.compact ? null : 'سوقك المحلي بين يديك'),
                  showBack: widget.showBack, onBack: widget.onBack, action: widget.headerAction,
                );

                final cardMarginInsets = EdgeInsets.symmetric(horizontal: cardMargin);

                // ── محتوى غير قابل للتمرير (تبويبات) ──────────────────────
                if (!widget.scrollable) {
                  return SizedBox(
                    height: cons.maxHeight,
                    child: AuthMetrics(
                      k: 1.0,
                      child: Column(children: [
                        header,
                        Expanded(
                          child: _Enter(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: mq.padding.bottom + 10),
                              child: AuthCard(
                                expand: true, margin: cardMarginInsets,
                                child: AuthTheme(child: widget.child),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  );
                }

                // ── قابل للتمرير (يتسع للشاشة دون تمرير متى أمكن) ─────────
                final hasFooter = widget.footer != null;
                final footerH = kFooterArtH * s + (hasFooter ? _kLinkExtra : 0.0);

                // معامل الضغط: شاشة الدخول فقط (ذات الزخرفة السفلية)؛ البقية k=1 كما كانت.
                var k = 1.0;
                if (widget.bottomWave) {
                  final avail = cons.maxHeight - headerH - footerH - 6.0;
                  k = ((avail - _kCardFixedH) / _kCardScalableH).clamp(_kMinK, 1.0).toDouble();
                }

                return SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  child: AuthMetrics(
                    k: k,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: cons.maxHeight),
                      child: IntrinsicHeight(
                        child: Column(children: [
                          header,
                          _Enter(child: AuthCard(margin: cardMarginInsets, child: AuthTheme(child: widget.child))),
                          const Spacer(),
                          if (widget.bottomWave) ...[
                            const SizedBox(height: 6),
                            // الزخرفة ملتصقة بأسفل الشاشة (تمتد خلف شريط التنقل) والسطر يتداخل مع قمتها
                            SizedBox(
                              width: w,
                              height: footerH,
                              child: Stack(children: [
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(painter: AuthFooterPainter(dark: dark)),
                                  ),
                                ),
                                if (hasFooter)
                                  Positioned(left: 0, right: 0, top: 0, child: widget.footer!),
                              ]),
                            ),
                          ] else ...[
                            if (hasFooter) widget.footer!,
                            SizedBox(height: mq.padding.bottom + 16),
                          ],
                        ]),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _Enter extends StatelessWidget {
  final Widget child;
  const _Enter({required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (_, t, ch) => Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, 22 * (1 - t)), child: ch),
        ),
        child: child,
      );
}

// ════════════════════════════════════════════════════════════════════════════
//  البطاقة: تعبئة زجاجية (لمعان أعلى ثم فحمي) + حدّ ذهبي رفيع نقي + ظل أسود عميق
//  + توهّج ذهبي داخلي خافت. لا هالة قرمزية خارجية: الخلفية حول البطاقة سوداء كما في المرجع.
//  (القيم مقيسة من صورة المرجع: حدّ ≈0.8–1dp، ظل خارجي (0,0,0)، لمعان علوي (48,44,49).)
// ════════════════════════════════════════════════════════════════════════════
class AuthCard extends StatelessWidget {
  final Widget child;
  final bool expand;
  final EdgeInsetsGeometry margin;
  const AuthCard({
    super.key,
    required this.child,
    this.expand = false,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final k = AuthMetrics.of(context);
    const r = 24.0;
    const border = 1.0;
    const innerR = r - border;

    // توهّج ذهبي داخلي: ثلاث حلقات متدرّجة الشفافية (≈4.5dp) تحاكي الإضاءة خلف الحدّ
    Widget glow(double width, double alpha) => Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(innerR),
                border: Border.all(color: _goldB.withValues(alpha: alpha), width: width),
              ),
            ),
          ),
        );

    // expand: القيود الصارمة تُمرَّر للمحتوى كما كانت (وإلا ينهار محتوى التبويبات)
    final inner = Stack(fit: expand ? StackFit.expand : StackFit.loose, children: [
      Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(20, 22 * k, 20, 18 * k),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(innerR),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [
                    Color(0xFF2E2A2F), Color(0xFF2A292D), Color(0xFF151216), Color(0xFF121012),
                    Color(0xFF1B191D), Color(0xFF1A191D), Color(0xFF121013), Color(0xFF131014),
                  ]
                : const [Color(0xFFFFFFFF), Color(0xFFF6FAFF), Color(0xFFEEF6FE)],
            stops: dark
                ? const [0.0, 0.15, 0.33, 0.50, 0.66, 0.76, 0.90, 1.0]
                : const [0.0, 0.55, 1.0],
          ),
        ),
        child: child,
      ),
      if (dark) ...[glow(4.5, 0.035), glow(3.0, 0.035), glow(1.5, 0.04)],
    ]);

    return Container(
      margin: margin,
      padding: const EdgeInsets.all(border),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_goldA, _goldB, _goldC],
        ),
        boxShadow: [
          // ظل داكن عميق تحت البطاقة (المرجع: (0,0,0) ملاصقاً للحدّ ثم يتلاشى إلى الخلفية)
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.85 : 0.14),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: expand ? SizedBox.expand(child: inner) : inner,
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  الهيدر: رسم + شعار + عنوان + عبارة + خط ذهبي
// ════════════════════════════════════════════════════════════════════════════
class _AuthHeader extends StatelessWidget {
  final double width, height, s, logoTop, logoD;
  final bool compact, dark, showBack;
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? action;

  const _AuthHeader({
    required this.width,
    required this.height,
    required this.s,
    required this.compact,
    required this.dark,
    required this.logoTop,
    required this.logoD,
    required this.title,
    required this.subtitle,
    required this.showBack,
    required this.onBack,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.of(context).padding.top;
    final artH = compact ? height + 70 * s : kHeaderArtH * s;
    final titleTop = compact ? logoTop + logoD + 6 * s : 339 * s;

    return SizedBox(
      width: width,
      height: height,
      child: Stack(clipBehavior: Clip.none, children: [
        // الرسم يمتد خلف البطاقة (تداخل) وخلف شريط الحالة
        Positioned(
          left: 0, right: 0, top: 0, height: artH,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: AuthHeaderPainter(dark: dark, compact: compact)),
            ),
          ),
        ),

        // الشعار: حلقة ذهبية رفيعة بلا خلفية ذهبية مصمتة (كما في المرجع). الأصل auth_logo.png
        // مستخرج من صورة المرجع (حلقة + شعار بزوايا شفافة).
        Positioned(
          top: logoTop, left: 0, right: 0,
          child: Center(
            child: Container(
              width: logoD, height: logoD,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: const Color(0xFFE9B964).withValues(alpha: 0.18), blurRadius: 14),
                  BoxShadow(color: Colors.black.withValues(alpha: 0.40), blurRadius: 16, offset: const Offset(0, 8)),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/auth_logo.png',
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) => Container(
                    color: c.primaryDark,
                    child: Icon(Icons.storefront_rounded, size: logoD * .5, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ),

        // العنوان
        Positioned(
          top: titleTop, left: 0, right: 0,
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                fontSize: (compact ? 52 : 64) * s,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1.15,
                shadows: const [Shadow(color: Color(0x73000000), blurRadius: 10, offset: Offset(0, 3))],
              ),
            ),
          ),
        ),

        if (subtitle != null) ...[
          Positioned(
            top: 434 * s, left: 0, right: 0,
            child: Center(
              child: Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 28.7 * s,
                  color: Colors.white.withValues(alpha: 0.95),
                  height: 1.3,
                  shadows: const [Shadow(color: Color(0x59000000), blurRadius: 6, offset: Offset(0, 2))],
                ),
              ),
            ),
          ),
          // الخط الذهبي المنحني (إلزامي تحت العبارة) — أسفلها بفراغ واضح كما في المرجع
          Positioned(
            top: 492 * s, left: 0, right: 0,
            child: Center(
              child: SizedBox(
                width: 182 * s, height: 22 * s,
                child: const CustomPaint(painter: GoldUnderlinePainter()),
              ),
            ),
          ),
        ],

        if (showBack)
          PositionedDirectional(
            start: 6, top: top + 4,
            child: IconButton(
              tooltip: 'رجوع',
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: onBack ?? () => Navigator.maybePop(context),
            ),
          ),
        if (action != null) PositionedDirectional(end: 6, top: top + 4, child: action!),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  ثيم الحقول داخل البطاقة: حقول مستديرة بخلفية داكنة/فاتحة وحدود ناعمة
// ════════════════════════════════════════════════════════════════════════════
class AuthTheme extends StatelessWidget {
  final Widget child;
  const AuthTheme({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context);
    final k = AuthMetrics.of(context);
    final dark = t.brightness == Brightness.dark;
    final fill = dark ? const Color(0xFF211F23) : const Color(0xFFF1F7FD);   // المرجع (32,30,35)
    final edge = dark ? const Color(0xFF4B434A) : const Color(0xFFB5C6D8);   // حدّ رمادي دافئ رفيع
    OutlineInputBorder b(Color col, [double w = 1.1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: col, width: w),
        );
    return Theme(
      data: t.copyWith(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: fill,
          isDense: false,
          // ارتفاع الحقل في المرجع ≈ 56dp (كان ≈ 61dp)
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: (14.5 * k).clamp(10.0, 14.5).toDouble()),
          labelStyle: TextStyle(color: c.textSecondary, fontSize: 15),
          floatingLabelStyle: TextStyle(color: c.primary, fontWeight: FontWeight.w700),
          hintStyle: TextStyle(color: c.textHint),
          // أيقونات بيضاء بارزة كما في المرجع (كانت رمادية باهتة)
          prefixIconColor: WidgetStateColor.resolveWith(
              (s) => s.contains(WidgetState.focused) ? c.primary : c.textPrimary),
          suffixIconColor: c.textPrimary,
          border: b(edge),
          enabledBorder: b(edge),
          focusedBorder: b(c.primary, 1.7),
          errorBorder: b(c.error),
          focusedErrorBorder: b(c.error, 1.7),
          disabledBorder: b(c.border.withValues(alpha: 0.5)),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: c.primary,
            overlayColor: c.primary,
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: c.primary,
            foregroundColor: Colors.white,
            overlayColor: Colors.white,
            minimumSize: const Size(64, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: c.accent.withValues(alpha: 0.55)),
            ),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      child: child,
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  أزرار
// ════════════════════════════════════════════════════════════════════════════
class AuthPrimaryButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final IconData? icon;
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon = Icons.arrow_forward_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = AuthMetrics.of(context);
    final enabled = onPressed != null;
    const r = 18.0;
    // ألوان الزر المقيسة من المرجع: أعلى (171,3,56) → وسط (158,1,49) → أسفل (93,1,23)
    final topC = Color.lerp(c.primary, c.primaryDark, 0.40)!;
    final midC = Color.lerp(c.primary, c.primaryDark, 0.62)!;
    final botC = Color.lerp(c.primaryDark, Colors.black, 0.25)!;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.5,
      child: Container(
        height: math.max(46.0, 54 * k),
        padding: const EdgeInsets.all(1.2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r),
          // حدّ ذهبي معدني رفيع
          gradient: const LinearGradient(colors: [_goldA, _goldB, _goldC]),
          boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.28), blurRadius: 16, offset: const Offset(0, 5))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(r - 1.2),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [topC, midC, botC],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
              child: InkWell(
                onTap: onPressed,
                child: Stack(children: [
                  // تعتيم أفقي خفيف نحو اليمين (المرجع: يسار (171) → يمين (129))
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [Colors.black.withValues(alpha: 0.0), Colors.black.withValues(alpha: 0.22)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // حافة علوية لامعة خفيفة (glossy)
                  Positioned(
                    left: 0, right: 0, top: 0, height: 16,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0.0)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: busy
                          ? const SizedBox(
                              key: ValueKey('b'), width: 24, height: 24,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.6))
                          // RTL ثابت: الأيقونة على يمين النص وتشير لليمين (غير معكوسة)
                          : Directionality(
                              key: const ValueKey('t'),
                              textDirection: TextDirection.rtl,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (icon != null) ...[
                                    Container(
                                      width: 28, height: 28,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2.0),
                                      ),
                                      child: Icon(icon, color: Colors.white, size: 18, textDirection: TextDirection.ltr),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Text(label,
                                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthOutlineButton extends StatelessWidget {
  final Widget leading;
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  const AuthOutlineButton({
    super.key,
    required this.leading,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = AuthMetrics.of(context);
    final dark = _isDark(context);
    final enabled = onPressed != null;
    const r = 18.0;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.5,
      child: Container(
        padding: const EdgeInsets.all(1.3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r),
          // حدّ ذهبي معدني
          gradient: const LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFFE9B964), Color(0xFFFFF1BE), Color(0xFFB9792F), _goldC],
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(r - 1.3),
          child: Material(
            color: Colors.transparent,
            // تعبئة زجاجية: المرجع أعلى (42,34,38) → أسفل (19,17,21)
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? const [Color(0xFF2A2226), Color(0xFF131115)]
                      : const [Color(0xFFFFFFFF), Color(0xFFF6FAFF)],
                ),
              ),
              child: InkWell(
                onTap: onPressed,
                child: SizedBox(
                  height: math.max(44.0, 50 * k),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    busy
                        ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.primary))
                        : leading,
                    const SizedBox(width: 12),
                    Text(label,
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// فاصل "أو" بخطّين أوضح (المرجع: خط (94,92,95) ونص (214,214,218))
class AuthOrDivider extends StatelessWidget {
  final String text;
  const AuthOrDivider({super.key, this.text = 'أو'});
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = c.textSecondary.withValues(alpha: 0.5);
    return Row(children: [
      Expanded(child: Divider(color: line, thickness: 1, height: 1)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(text,
            style: TextStyle(color: c.textPrimary.withValues(alpha: 0.85), fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      Expanded(child: Divider(color: line, thickness: 1, height: 1)),
    ]);
  }
}

/// سطر أسفل البطاقة: "ليس لديك حساب؟ إنشاء حساب" بخطوط ذهبية على الجانبين
class AuthFooterLink extends StatelessWidget {
  final String question;
  final String action;
  final VoidCallback? onTap;
  const AuthFooterLink({super.key, required this.question, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget line() => Expanded(
          child: Container(
            height: 1.2,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [c.accent.withValues(alpha: 0.0), c.accent, c.accent.withValues(alpha: 0.0)]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
      child: Row(children: [
        line(),
        Text(question, style: TextStyle(color: c.textPrimary, fontSize: 14.5)),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            child: Text(action,
                style: TextStyle(color: authLinkColor(context), fontSize: 15, fontWeight: FontWeight.w900)),
          ),
        ),
        line(),
      ]),
    );
  }
}
