// lib/widgets/offer_widgets.dart
//
// ════════════════════════════════════════════════════════════════════════════
//  «العرض الخاص» — مكوّنات الواجهة (مرجع للمطورين)
// ════════════════════════════════════════════════════════════════════════════
//
//  مبادئ التصميم المعتمدة (مستخلصة من ممارسات المتاجر الكبرى لـ Flash Sale):
//   1) الإلحاح الصادق: العدّاد حقيقي (ساعة الخادم) وينتهي العرض فعلاً عند صفره؛ لا
//      مخزون وهمي ولا «تجدّد العدّاد» تلقائياً. الصدق هنا شرط نظامي وتسويقي معاً.
//   2) تدرّج الإلحاح: أكثر من يوم = هادئ (أيام+ساعات)، أقل من 24 ساعة = «ينتهي اليوم»،
//      أقل من ساعة = لون أحمر + نبض خفيف. لا نصرخ إلا حين يكون الإلحاح حقيقياً.
//   3) ثلاثة أرقام تكفي العين: نسبة الخصم، السعر الجديد، الوقت المتبقي؛ والسعر القديم
//      مشطوب بجانبه، والتوفير بالمبلغ الفعلي.
//   4) أرقام ثابتة العرض (tabular figures) داخل خانات منفصلة (أيام|ساعات|دقائق|ثواني)
//      حتى لا يهتز التخطيط كل ثانية.
//   5) الانتهاء ينظّف الواجهة: عند الصفر يُستدعى onExpired فيعيد الأب بناء نفسه
//      (يختفي الشريط ويعود السعر العادي) بدل ترك عدّاد عالق على 00:00:00.
//   6) إمكانية الوصول: Semantics بنص مقروء («باقي ٣ ساعات و١٢ دقيقة»)، والنبض يُعطَّل
//      عند تفعيل «تقليل الحركة» (MediaQuery.disableAnimations).
//   7) الخادم هو الحَكَم: هذه المكوّنات للعرض فقط؛ السعر عند الطلب يحسبه offer.js.
//
//  كل الألوان من context.colors (لا ألوان خام سوى الأبيض فوق التدرّجات).
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/product_model.dart';
import '../services/server_clock.dart';
import '../utils/app_colors.dart';
import '../utils/currencies.dart';

/// أجزاء الوقت المتبقي.
class OfferRemaining {
  final int days, hours, minutes, seconds;
  final Duration total;
  const OfferRemaining(this.days, this.hours, this.minutes, this.seconds, this.total);

  factory OfferRemaining.of(Duration d) {
    final t = d.isNegative ? Duration.zero : d;
    return OfferRemaining(t.inDays, t.inHours % 24, t.inMinutes % 60, t.inSeconds % 60, t);
  }

  bool get expired => total <= Duration.zero;
  bool get lastHour => total < const Duration(hours: 1);
  bool get today => total < const Duration(hours: 24);

  /// نص مقروء للقارئ الصوتي.
  String get spoken {
    final p = <String>[];
    if (days > 0) p.add('$days يوم');
    if (hours > 0) p.add('$hours ساعة');
    if (minutes > 0 && days == 0) p.add('$minutes دقيقة');
    if (p.isEmpty) p.add('$seconds ثانية');
    return 'باقي ${p.join(' و')}';
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

/// يعيد بناء [builder] كل ثانية حتى نهاية العرض، ثم يستدعي [onExpired] مرة واحدة.
/// لا يستخدم أي عدّاد إن كان العرض منتهياً أصلاً. يتوقف تلقائياً عند dispose.
class OfferTicker extends StatefulWidget {
  final DateTime endsAt;
  final Widget Function(BuildContext, OfferRemaining) builder;
  final VoidCallback? onExpired;
  const OfferTicker({super.key, required this.endsAt, required this.builder, this.onExpired});

  @override
  State<OfferTicker> createState() => _OfferTickerState();
}

class _OfferTickerState extends State<OfferTicker> {
  Timer? _timer;
  bool _fired = false;
  late OfferRemaining _rem;

  OfferRemaining _calc() => OfferRemaining.of(widget.endsAt.difference(ServerClock.now()));

  @override
  void initState() {
    super.initState();
    _rem = _calc();
    _start();
  }

  @override
  void didUpdateWidget(covariant OfferTicker old) {
    super.didUpdateWidget(old);
    if (old.endsAt != widget.endsAt) {
      _fired = false;
      _rem = _calc();
      _start();
    }
  }

  void _start() {
    _timer?.cancel();
    if (_rem.expired) {
      _fireExpired();
      return;
    }
    // نحاذي النبضة مع بداية الثانية الحقيقية كي لا يقفز الرقم متأخراً.
    final ms = _rem.total.inMilliseconds % 1000;
    _timer = Timer(Duration(milliseconds: ms == 0 ? 1000 : ms), () {
      _tick();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    });
  }

  void _tick() {
    if (!mounted) return;
    final r = _calc();
    setState(() => _rem = r);
    if (r.expired) {
      _timer?.cancel();
      _fireExpired();
    }
  }

  void _fireExpired() {
    if (_fired) return;
    _fired = true;
    // خارج مرحلة البناء الحالية.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onExpired?.call();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _rem);
}

/// شارة «-25٪» مع لهب صغير — لبطاقة المنتج.
class OfferBadge extends StatelessWidget {
  final int percent;
  const OfferBadge({super.key, required this.percent});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [c.error, c.warning]),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.local_fire_department_rounded, size: 12, color: Colors.white),
        const SizedBox(width: 2),
        Text('-$percent%',
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
      ]),
    );
  }
}

/// شريط مصغّر للعدّاد أسفل صورة بطاقة المنتج: «⏱ 05:12:09» أو «⏱ 2 ي 5 س».
class OfferMiniTimer extends StatelessWidget {
  final DateTime endsAt;
  final VoidCallback? onExpired;
  const OfferMiniTimer({super.key, required this.endsAt, this.onExpired});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OfferTicker(
      endsAt: endsAt,
      onExpired: onExpired,
      builder: (ctx, r) {
        final text = r.days > 0
            ? '${r.days} ي ${r.hours} س'
            : '${_two(r.hours)}:${_two(r.minutes)}:${_two(r.seconds)}';
        return Semantics(
          label: r.spoken,
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              // خلفية داكنة ثابتة (لا textPrimary: يصير فاتحاً في الداكن فيضيع النص الأبيض)
              color: r.lastHour ? c.error : Colors.black.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.timer_outlined, size: 11, color: Colors.white),
              const SizedBox(width: 3),
              Text(text,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        );
      },
    );
  }
}

/// البانر الكبير في صفحة المنتج: عنوان + خانات (يوم/ساعة/دقيقة/ثانية) + شريط تقدّم + التوفير.
class OfferBanner extends StatefulWidget {
  final ProductModel product;
  /// سعر الوحدة العادي/الحالي للخيار المختار (لحساب التوفير بدقة).
  final double regularUnit;
  final double offerUnit;
  final VoidCallback? onExpired;
  const OfferBanner({
    super.key,
    required this.product,
    required this.regularUnit,
    required this.offerUnit,
    this.onExpired,
  });

  @override
  State<OfferBanner> createState() => _OfferBannerState();
}

class _OfferBannerState extends State<OfferBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = widget.product;
    final end = p.dealEndsAt;
    if (end == null || !p.isOfferLive) return const SizedBox.shrink();
    final saving = (widget.regularUnit - widget.offerUnit);
    final reduce = MediaQuery.of(context).disableAnimations;

    return OfferTicker(
      endsAt: end,
      onExpired: widget.onExpired,
      builder: (ctx, r) {
        // النبض فقط في الساعة الأخيرة وإن لم يُطلب تقليل الحركة.
        // (يُؤجَّل لما بعد البناء: تحريك المتحكّم أثناء build يسبب خطأ setState during build)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (r.lastHour && !reduce) {
            if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
          } else if (_pulse.isAnimating) {
            _pulse.stop();
            _pulse.value = 0;
          }
        });
        final hot = r.lastHour;
        final grad = hot ? [c.error, c.warning] : [c.primaryDark, c.primary];
        final headline = hot
            ? 'آخر دقائق — ينتهي العرض قريباً!'
            : r.today
                ? 'ينتهي العرض اليوم'
                : 'عرض خاص لفترة محدودة';

        return Semantics(
          container: true,
          label: 'عرض خاص خصم ${p.offerPercent} بالمئة، ${r.spoken}',
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (_, child) => Transform.scale(scale: 1 + _pulse.value * 0.012, child: child),
            child: Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: grad, begin: Alignment.topRight, end: Alignment.bottomLeft),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: grad.first.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 6))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(headline,
                        style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                    child: Text('وفّر ${p.offerPercent}%',
                        style: TextStyle(color: hot ? c.error : c.primaryDark, fontSize: 12.5, fontWeight: FontWeight.w900)),
                  ),
                ]),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (r.days > 0) ...[_Cell(value: r.days, label: 'يوم'), const _Colon()],
                  _Cell(value: r.hours, label: 'ساعة'),
                  const _Colon(),
                  _Cell(value: r.minutes, label: 'دقيقة'),
                  const _Colon(),
                  _Cell(value: r.seconds, label: 'ثانية'),
                ]),
                if (saving > 0) ...[
                  const SizedBox(height: 10),
                  Text('توفّر ${formatMoney(saving)} ${p.currencySymbol} على كل قطعة',
                      style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ],
                ..._progress(p, r),
              ]),
            ),
          ),
        );
      },
    );
  }

  /// شريط الوقت المتبقي — يظهر فقط إن عُرفت بداية العرض (offerStartsAt) فيكون صادقاً رياضياً.
  List<Widget> _progress(ProductModel p, OfferRemaining r) {
    final st = p.offerStartsAt;
    final end = p.dealEndsAt;
    if (st == null || end == null) return const [];
    final total = end.difference(st).inMilliseconds;
    if (total <= 0) return const [];
    final left = (r.total.inMilliseconds / total).clamp(0.0, 1.0);
    return [
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: left,
          minHeight: 6,
          backgroundColor: Colors.white.withValues(alpha: 0.28),
          valueColor: const AlwaysStoppedAnimation(Colors.white),
        ),
      ),
    ];
  }
}

class _Cell extends StatelessWidget {
  final int value;
  final String label;
  const _Cell({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 54,
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        alignment: Alignment.center,
        child: Text(_two(value),
            textDirection: TextDirection.ltr,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()])),
      ),
      const SizedBox(height: 3),
      Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 10.5)),
    ]);
  }
}

class _Colon extends StatelessWidget {
  const _Colon();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
        child: Text(':', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 20, fontWeight: FontWeight.w900)),
      );
}

/// يغلّف أي واجهة تعرض سعر منتج: يعيد بناءها لحظة انتهاء العرض الخاص كي يعود السعر العادي
/// فوراً دون انتظار إعادة تحميل القائمة. إن لم يكن العرض فعّالاً يبني مباشرة بلا أي مؤقّت.
class OfferExpiryRebuilder extends StatefulWidget {
  final ProductModel product;
  final WidgetBuilder builder;
  const OfferExpiryRebuilder({super.key, required this.product, required this.builder});

  @override
  State<OfferExpiryRebuilder> createState() => _OfferExpiryRebuilderState();
}

class _OfferExpiryRebuilderState extends State<OfferExpiryRebuilder> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void didUpdateWidget(covariant OfferExpiryRebuilder old) {
    super.didUpdateWidget(old);
    if (old.product.dealEndsAt != widget.product.dealEndsAt) _arm();
  }

  void _arm() {
    _t?.cancel();
    final end = widget.product.dealEndsAt;
    if (end == null || !widget.product.isOfferLive) return;
    final wait = end.difference(ServerClock.now());
    // أقصى انتظار آمن: Timer يتحمّل أياماً، لكن نحدّ بـ 24س ونعيد الترتيب.
    final d = wait > const Duration(hours: 24) ? const Duration(hours: 24) : wait + const Duration(milliseconds: 200);
    _t = Timer(d, () {
      if (!mounted) return;
      setState(() {});
      _arm();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
