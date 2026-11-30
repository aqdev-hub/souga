// lib/widgets/purchase_guide.dart
//
// ✅ إرشاد الشراء (Guidance) لمنتج متعدد الخيارات عند محاولة الشراء/الإضافة
// للسلة قبل أن يختار المستخدم خياراً بنفسه.
//
// - الخطوة الأولى: سهم منحنٍ منقّط + ظلّ خفيف حول منطقة الخيارات + دائرة منقّطة نابضة.
// - بعد اختيار خيار: تختفي الخطوة الأولى وتظهر الحركة نفسها بالضبط للخطوة الثانية
//   (الخطوة الفعلية التالية = أزرار الشراء).
//
// التنفيذ: CustomPainter واحد (_GuidePainter) + AnimationController واحد تملكه
// الشاشة الأب (يُحرَّر في dispose هناك) ويُمرَّر هنا كـ Animation<double>.
// لا يتعارض مع النص: السهم في شريط علوي محجوز فوق المحتوى، والظلّ شفاف،
// والعنصر كله IgnorePointer فلا يعترض اللمس. يحترم MediaQuery.disableAnimations
// (رسم ثابت بلا حركة) وRTL، ويستخدم context.colors فقط.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

enum GuideRing {
  /// دائرة حول بداية منطقة الخيارات.
  optionsCircle,
  /// حبّة (pill) حول زر «شراء الآن».
  buyButton,
}

class PurchaseGuide extends StatelessWidget {
  final bool active;
  final Animation<double> animation; // 0..1 متكرر (يملكه الأب)
  final GuideRing ring;
  final String hint;
  final Widget child;

  const PurchaseGuide({
    super.key,
    required this.active,
    required this.animation,
    required this.ring,
    required this.hint,
    required this.child,
  });

  static const double bandH = 60;

  @override
  Widget build(BuildContext context) {
    if (!active) return child; // بلا أي تكلفة عند عدم التفعيل
    final c = context.colors;
    final reduce = MediaQuery.of(context).disableAnimations;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Stack(children: [
      Padding(padding: const EdgeInsets.only(top: bandH), child: child),
      Positioned(
        top: 0, left: 0, right: 0, height: bandH,
        child: IgnorePointer(
          child: Align(
            alignment: Alignment.topCenter,
            child: Semantics(
              liveRegion: true,
              child: Text(hint,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.primary)),
            ),
          ),
        ),
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _GuidePainter(
                t: animation,
                color: c.primary,
                rtl: rtl,
                ring: ring,
                reduce: reduce,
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

  _GuidePainter({
    required this.t,
    required this.color,
    required this.rtl,
    required this.ring,
    required this.reduce,
  }) : super(repaint: t);

  static const double _H = PurchaseGuide.bandH;

  /// يرسم مساراً منقّطاً (نقاط مستديرة) مع إزاحة متحركة.
  void _dotted(Canvas canvas, Path path, Paint p, double phase) {
    const dash = 0.1, gap = 7.0; // dash≈نقطة
    for (final m in path.computeMetrics()) {
      var d = phase % (dash + gap);
      d = d - (dash + gap);
      while (d < m.length) {
        final s = math.max(0.0, d), e = math.min(m.length, d + dash);
        if (e > s) canvas.drawPath(m.extractPath(s, e), p);
        d += dash + gap;
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = reduce ? 0.35 : t.value; // رسم ثابت عند تعطيل الحركة
    final pulse = reduce ? 0.0 : (math.sin(2 * math.pi * v) + 1) / 2; // 0..1
    final phase = reduce ? 0.0 : v * 40;

    // ── 1) منطقة الظلّ (خفيفة جداً + حدّ منقّط) ──
    final area = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, _H, size.width, size.height - _H), const Radius.circular(14));
    canvas.drawRRect(area, Paint()..color = color.withValues(alpha: 0.05 + 0.03 * pulse));
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.35);
    _dotted(canvas, Path()..addRRect(area), border, phase);

    // ── 2) الدائرة/الحبّة المنقّطة النابضة ──
    late final Rect ringRect;
    if (ring == GuideRing.optionsCircle) {
      final cx = rtl ? size.width - 56 : 56.0;
      final r = 30 + 5 * pulse;
      ringRect = Rect.fromCircle(center: Offset(cx, _H + 42), radius: r);
    } else {
      final cx = rtl ? size.width * 0.25 : size.width * 0.75;
      final w = size.width * 0.46 + 8 * pulse, h = 56 + 6 * pulse;
      ringRect = Rect.fromCenter(center: Offset(cx, _H + 24), width: w, height: h);
    }
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.95 - 0.35 * pulse);
    _dotted(canvas, Path()..addRRect(RRect.fromRectAndRadius(ringRect, Radius.circular(ringRect.shortestSide / 2))), ringPaint, phase);

    // ── 3) السهم المنحني المنقّط: من الطرف المقابل في الشريط العلوي إلى أعلى الدائرة ──
    final start = Offset(rtl ? 36 : size.width - 36, 40);
    final end = Offset(ringRect.center.dx, ringRect.top - 4);
    final ctrl = Offset((start.dx + end.dx) / 2, 14.0);
    final curve = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
    final arrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color;
    _dotted(canvas, curve, arrow, phase);

    // رأس السهم: اتجاه المماس عند النهاية
    final tan = Offset(end.dx - ctrl.dx, end.dy - ctrl.dy);
    final ang = math.atan2(tan.dy, tan.dx);
    const L = 11.0, spread = 0.5;
    final head = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(end.dx - L * math.cos(ang - spread), end.dy - L * math.sin(ang - spread))
      ..moveTo(end.dx, end.dy)
      ..lineTo(end.dx - L * math.cos(ang + spread), end.dy - L * math.sin(ang + spread));
    canvas.drawPath(head, arrow..strokeWidth = 2.8);
  }

  @override
  bool shouldRepaint(_GuidePainter o) =>
      o.color != color || o.rtl != rtl || o.ring != ring || o.reduce != reduce;
}
