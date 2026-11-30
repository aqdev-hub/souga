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
    if (!widget.active && !band) return widget.child;
    final c = context.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final reduce = MediaQuery.of(context).disableAnimations;

    return Stack(clipBehavior: Clip.none, children: [
      Padding(
        padding: EdgeInsets.only(top: band ? PurchaseGuide.bandH : 0),
        child: widget.child,
      ),
      if (widget.active && band && widget.hint.isNotEmpty)
        Positioned(
          top: 0, left: 0, right: 0, height: PurchaseGuide.bandH,
          child: IgnorePointer(
            child: Align(
              alignment: Alignment.topCenter,
              child: Semantics(
                liveRegion: true,
                child: Text(widget.hint,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.primary)),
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
                  color: c.primary,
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

class _GuidePainter extends CustomPainter {
  final Animation<double> t;
  final Color color;
  final bool rtl;
  final GuideRing ring;
  final bool reduce;
  final double top; // ارتفاع الشريط العلوي المحجوز (0 = بلا شريط)

  _GuidePainter({
    required this.t,
    required this.color,
    required this.rtl,
    required this.ring,
    required this.reduce,
    required this.top,
  }) : super(repaint: t);

  /// مسار منقّط (نقاط مستديرة) مع إزاحة متحركة.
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

  @override
  void paint(Canvas canvas, Size size) {
    final v = reduce ? 0.35 : t.value;
    final pulse = reduce ? 0.0 : (math.sin(2 * math.pi * v) + 1) / 2;
    final phase = reduce ? 0.0 : v * 40;
    final childH = size.height - top;

    // 1) منطقة الظلّ: شفافة جداً + حدّ منقّط
    final area = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top, size.width, childH), const Radius.circular(14));
    canvas.drawRRect(area, Paint()..color = color.withValues(alpha: 0.05 + 0.03 * pulse));
    _dotted(
        canvas,
        Path()..addRRect(area),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.35),
        phase);

    // 2) الدائرة/الإطار النابض
    final Rect ringRect;
    switch (ring) {
      case GuideRing.optionsCircle:
        ringRect = Rect.fromCircle(
            center: Offset(rtl ? size.width - 56 : 56.0, top + 42), radius: 30 + 5 * pulse);
        break;
      case GuideRing.buyButton:
        ringRect = Rect.fromCenter(
            center: Offset(rtl ? size.width * 0.25 : size.width * 0.75, top + 24),
            width: size.width * 0.46 + 8 * pulse,
            height: 56 + 6 * pulse);
        break;
      case GuideRing.fit:
        ringRect = Rect.fromLTWH(0, top, size.width, childH).inflate(2 + 3 * pulse);
        break;
    }
    _dotted(
        canvas,
        Path()..addRRect(RRect.fromRectAndRadius(ringRect, Radius.circular(math.min(ringRect.shortestSide / 2, 18)))),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.95 - 0.35 * pulse),
        phase);

    // 3) السهم المنحني المنقّط نحو الحلقة
    final Offset start, end, ctrl;
    if (top > 0) {
      // من الطرف المقابل في الشريط العلوي إلى أعلى الحلقة
      start = Offset(rtl ? 36 : size.width - 36, 40);
      final ex = ring == GuideRing.fit
          ? (rtl ? size.width - 48 : 48.0)
          : ringRect.center.dx;
      end = Offset(ex, ringRect.top - 4);
      ctrl = Offset((start.dx + end.dx) / 2, 14.0);
    } else {
      // بلا شريط: السهم يعلو العنصر ويهبط عليه (أيقونات صغيرة)
      end = Offset(ringRect.center.dx, ringRect.top - 4);
      start = Offset(end.dx + (rtl ? -46 : 46), end.dy - 44);
      ctrl = Offset((start.dx + end.dx) / 2 + (rtl ? 6 : -6), end.dy - 60);
    }
    final arrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color;
    _dotted(canvas, Path()..moveTo(start.dx, start.dy)..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy), arrow, phase);

    final ang = math.atan2(end.dy - ctrl.dy, end.dx - ctrl.dx);
    const len = 11.0, spread = 0.5;
    final head = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(end.dx - len * math.cos(ang - spread), end.dy - len * math.sin(ang - spread))
      ..moveTo(end.dx, end.dy)
      ..lineTo(end.dx - len * math.cos(ang + spread), end.dy - len * math.sin(ang + spread));
    canvas.drawPath(head, arrow..strokeWidth = 2.8);
  }

  @override
  bool shouldRepaint(_GuidePainter o) =>
      o.color != color || o.rtl != rtl || o.ring != ring || o.reduce != reduce || o.top != top;
}
