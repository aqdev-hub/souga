// lib/widgets/purchase_guide.dart
//
// ✅ إرشاد الشراء (Guidance): سهم منحنٍ منقّط + ظلّ خفيف حول المنطقة + دائرة/إطار
// منقّط نابض يوجّه المشتري إلى الخطوة التالية الفعلية، ويستمر عبر الشاشات
// (الخيارات ← أزرار الشراء ← تبويب السلة ← زر إتمام الطلب ← حقول الدفع ← تأكيد الطلب)
// حتى يتم الطلب. المنسّق: PurchaseGuideFlow (ملف purchase_guide_flow.dart).
//
// التنفيذ: CustomPainter واحد + AnimationController واحد داخل الـ widget
// (يُنشأ فقط أثناء active ويُحرَّر في dispose / عند الإيقاف) — لا يوجد أكثر من
// إرشاد نشط في الوقت نفسه. يحترم MediaQuery.disableAnimations (رسم ثابت)،
// RTL، ويستخدم context.colors فقط. IgnorePointer فلا يعترض اللمس.
// الشريط العلوي المحجوز (reserveBand) يمنع تغطية النص بالسهم.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

enum GuideRing {
  /// دائرة حول بداية منطقة الخيارات.
  optionsCircle,
  /// حبّة حول زر «شراء الآن» (نصف العرض في جهة النهاية).
  buyButton,
  /// إطار منقّط يحيط بالعنصر نفسه (حقل، زر، أيقونة).
  fit,
}

class PurchaseGuide extends StatefulWidget {
  /// هل الإرشاد (الرسم والحركة) فعّال الآن على هذا العنصر؟
  final bool active;
  /// يحجز الشريط العلوي دائماً (حتى وهو غير فعّال) لتفادي قفز التخطيط أثناء
  /// تنقّل الإرشاد بين حقول نموذج. الافتراضي: يُحجز فقط أثناء active.
  final bool reserveBand;
  /// بلا شريط علوي إطلاقاً (للأيقونات الصغيرة كتبويب السلة): السهم يعلو العنصر.
  final bool noBand;
  final GuideRing ring;
  final String hint;
  final Widget child;

  const PurchaseGuide({
    super.key,
    required this.active,
    required this.ring,
    required this.child,
    this.hint = '',
    this.reserveBand = false,
    this.noBand = false,
  });

  static const double bandH = 60;

  @override
  State<PurchaseGuide> createState() => _PurchaseGuideState();
}

class _PurchaseGuideState extends State<PurchaseGuide> with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  void _sync() {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (widget.active && !reduce) {
      _ctrl ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
      if (!_ctrl!.isAnimating) _ctrl!.repeat();
    } else {
      _ctrl?.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PurchaseGuide old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _sync();
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final band = !widget.noBand && (widget.active || widget.reserveBand);
    // ⚠️ لا نُرجع widget.child مباشرة عند عدم النشاط: تغيّر موضع الابن في الشجرة (Stack ↔ مباشر)
    // كان يُعيد إنشاء State للابن (مثل اختيارات المتغيرات) فيضيع اختيار المستخدم وتتكرر حلقة الإرشاد.
    // البنية هنا ثابتة دائماً؛ يتغير فقط الحشو والطبقات العلوية.
    final c = context.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final reduce = MediaQuery.of(context).disableAnimations;

    return Stack(clipBehavior: Clip.none, children: [
      Padding(
        // إطار الخيارات يحيط بالمحتوى من الخارج (لا يقطع الألوان ولا يلامس «اللون:»)
        padding: (widget.active && widget.ring == GuideRing.optionsCircle)
            ? EdgeInsets.fromLTRB(10, (band ? PurchaseGuide.bandH : 0) + 8, 10, 8)
            : EdgeInsets.only(top: band ? PurchaseGuide.bandH : 0),
        child: widget.child,
      ),
      if (widget.active && band && widget.hint.isNotEmpty)
        Positioned(
          top: 0, height: 42,
          // النص بجانب الشارة في جهة البداية (يمين في RTL)، دون انعكاس
          left: rtl ? 12 : 12 + 34 + 8,
          right: rtl ? 12 + 34 + 8 : 12,
          child: IgnorePointer(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                liveRegion: true,
                // يصغُر النص تلقائياً بدل القصّ إذا ضاق الشريط
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(widget.hint,
                      maxLines: 1,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c.accent)),
                ),
              ),
            ),
          ),
        ),
      if (widget.active)
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                // الـ Painter يستمع للـ controller مباشرة (بلا إعادة بناء الشجرة).
                painter: _GuidePainter(
                  t: _ctrl ?? const AlwaysStoppedAnimation<double>(0.35),
                  color: c.accent,          // ✅ ذهبي بارز بدل لون الحقول
                  badgeBg: c.surface,
                  badgeIcon: c.primary,
                  rtl: rtl,
                  ring: widget.ring,
                  reduce: reduce,
                  top: band ? PurchaseGuide.bandH : 0,
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// أيقونة الشارة العائمة. (أسلوب الشارة/الموجات منقول من OtpHero في شاشة «نسيت كلمة المرور»؛
/// نستخدم أيقونة لمس لأن القفل يوحي بالمنع داخل رحلة الشراء — غيّر السطر التالي إن أردت القفل.)
const IconData _kGuideIcon = Icons.touch_app_rounded;

class _GuidePainter extends CustomPainter {
  final Animation<double> t;
  final Color color;   // ذهبي بارز (يختلف عن لون الحقول)
  final Color badgeBg;
  final Color badgeIcon;
  final bool rtl;
  final GuideRing ring;
  final bool reduce;
  final double top; // ارتفاع الشريط العلوي المحجوز (0 = بلا شريط)

  _GuidePainter({
    required this.t,
    required this.color,
    required this.badgeBg,
    required this.badgeIcon,
    required this.rtl,
    required this.ring,
    required this.reduce,
    required this.top,
  }) : super(repaint: t);

  /// مسار منقّط (نقاط مستديرة) مع إزاحة متحركة — للسهم فقط.
  void _dotted(Canvas canvas, Path path, Paint p, double phase) {
    const dash = 0.1, gap = 7.0;
    for (final m in path.computeMetrics()) {
      var d = (phase % (dash + gap)) - (dash + gap);
      while (d < m.length) {
        final s = math.max(0.0, d), e = math.min(m.length, d + dash);
        if (e > s) canvas.drawPath(m.extractPath(s, e), p);
        d += dash + gap;
      }
    }
  }

  RRect _rr(Rect r) => RRect.fromRectAndRadius(r, Radius.circular(math.min(r.shortestSide / 2, 16)));

  @override
  void paint(Canvas canvas, Size size) {
    final v = reduce ? 0.35 : t.value;
    final childH = size.height - top;

    // ── 1) الهدف: مستطيل يطابق حجم العنصر الفعلي تماماً (بلا أرقام ثابتة) ──
    final Rect target;
    switch (ring) {
      case GuideRing.buyButton:
        // «شراء الآن»: نصف عرض الصف في جهة النهاية، بارتفاع الصف الفعلي.
        final w = size.width * 0.5;
        target = Rect.fromLTWH(rtl ? 0 : size.width - w, top, w, childH);
        break;
      case GuideRing.optionsCircle:
        // ✅ نُدخل الإطار 10px أفقياً: الإطار العريض كان يلامس حافة الشاشة فتُقصّ
        // الموجات والشارة عند الحافة (ظهر ذلك في فيديو المستخدم).
        target = Rect.fromLTWH(6, top + 2, math.max(0.0, size.width - 12), math.max(0.0, childH - 4));
        break;
      case GuideRing.fit:
        target = Rect.fromLTWH(0, top, size.width, childH);
        break;
    }
    final base = ring == GuideRing.optionsCircle ? target : target.inflate(3);
    final spread = ring == GuideRing.optionsCircle
        ? 6.0
        : math.min(16.0, math.max(6.0, target.shortestSide * 0.35)); // موجات أصغر للعناصر الصغيرة

    // ── 2) موجتان تتمددان وتتلاشيان (نفس إيقاع OtpHero: دورة واحدة، إزاحة 0.5) ──
    if (!reduce) {
      for (final shift in const [0.0, 0.5]) {
        final k = (v + shift) % 1.0;
        final r = _rr(base.inflate(2 + spread * k));
        canvas.drawRRect(r, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = color.withValues(alpha: (1 - k) * 0.55));
      }
    }
    // حدّ ذهبي ثابت + توهّج خفيف
    final glow = reduce ? 0.0 : (math.sin(2 * math.pi * v) + 1) / 2;
    canvas.drawRRect(_rr(base), Paint()..color = color.withValues(alpha: 0.06 + 0.05 * glow));
    canvas.drawRRect(_rr(base), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = color.withValues(alpha: 0.95));

    // ── 3) الشارة العائمة (دائرة بحدّ ذهبي + أيقونة) عند ركن الهدف في جهة البداية ──
    // مع الشريط العلوي: الشارة تطفو داخل الشريط فوق الإطار (لا تغطي عنوان
    // «المقاس/اللون» ولا تُقصّ عند حافة الشاشة). بدون شريط: عند ركن العنصر كما كانت.
    final inBand = top > 0;
    final bd = inBand ? 34.0 : math.min(40.0, math.max(28.0, target.shortestSide * 0.8)); // قطر الشارة
    final float = reduce ? 0.0 : math.sin(v * math.pi * 2) * 2.5;
    final Offset badgeC;
    if (inBand) {
      final bx = rtl ? size.width - bd / 2 - 12 : bd / 2 + 12;
      badgeC = Offset(bx, 21 + float);
    } else {
      final bx = rtl ? base.right - 6 : base.left + 6; // ركن البداية العلوي
      badgeC = Offset(bx, base.top + float);
    }
    if (!reduce) {
      for (final shift in const [0.0, 0.5]) {
        final k = (v + shift) % 1.0;
        canvas.drawCircle(badgeC, bd / 2 * (1 + k * (inBand ? 0.4 : 0.7)), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: (1 - k) * 0.45));
      }
    }
    canvas.drawCircle(badgeC + const Offset(0, 3), bd / 2, Paint()..color = Colors.black.withValues(alpha: 0.22)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawCircle(badgeC, bd / 2, Paint()..color = badgeBg);
    canvas.drawCircle(badgeC, bd / 2, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = color);
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(_kGuideIcon.codePoint),
        style: TextStyle(fontSize: bd * 0.55, fontFamily: _kGuideIcon.fontFamily, package: _kGuideIcon.fontPackage, color: badgeIcon),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, badgeC - Offset(tp.width / 2, tp.height / 2));

    // ── 4) السهم المنقّط من الشريط العلوي (النص) إلى الشارة ──
    final phase = reduce ? 0.0 : v * 40;
    final arrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color;
    Offset start, end, ctrl;
    if (inBand) {
      // سهم قصير منقّط ينزل من تحت النص ويشير بحدّ رأسه إلى أعلى الإطار.
      // dir: اتجاه الانحناء نحو داخل الشاشة من جهة البداية (RTL: لليسار).
      final dir = rtl ? -1.0 : 1.0;
      final sx = rtl ? size.width - 12 - bd - 8 - 26 : 12 + bd + 8 + 26;
      start = Offset(sx, 34);
      end = Offset(sx + dir * 34, base.top - 4);
      ctrl = Offset(end.dx, start.dy); // ينحني ثم ينزل عمودياً فيشير رأس السهم للأسفل نحو الإطار
    } else {
      end = Offset(badgeC.dx, badgeC.dy - bd / 2 - 3);
      start = Offset(end.dx + (rtl ? -46 : 46), end.dy - 40);
      ctrl = Offset((start.dx + end.dx) / 2 + (rtl ? 6 : -6), end.dy - 56);
    }
    _dotted(canvas, Path()..moveTo(start.dx, start.dy)..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy), arrow, phase);
    final ang = math.atan2(end.dy - ctrl.dy, end.dx - ctrl.dx);
    const len = 11.0, headSpread = 0.5;
    final head = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(end.dx - len * math.cos(ang - headSpread), end.dy - len * math.sin(ang - headSpread))
      ..moveTo(end.dx, end.dy)
      ..lineTo(end.dx - len * math.cos(ang + headSpread), end.dy - len * math.sin(ang + headSpread));
    canvas.drawPath(head, arrow..strokeWidth = 2.8);
  }

  @override
  bool shouldRepaint(_GuidePainter o) =>
      o.color != color || o.badgeBg != badgeBg || o.badgeIcon != badgeIcon || o.rtl != rtl ||
      o.ring != ring || o.reduce != reduce || o.top != top;
}
