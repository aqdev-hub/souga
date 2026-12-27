// lib/screens/seller/offer_sheet.dart
//
// ورقة «العرض الخاص» للبائع: يختار نسبة الخصم والمدة، يرى المعاينة (السعر الجديد/التوفير/
// وقت الانتهاء) ثم يفعّل. إن كان هناك عرض فعّال تظهر حالته مع «تمديد» و«إنهاء الآن».
// المنطق في OfferService (الكتابة) وProductModel (الحساب) — هذه الشاشة عرض وإدخال فقط.
import 'package:flutter/material.dart';
import '../../models/product_model.dart';
import '../../services/offer_service.dart';
import '../../services/server_clock.dart';
import '../../utils/app_colors.dart';
import '../../utils/currencies.dart';
import '../../widgets/offer_widgets.dart';

Future<void> showOfferSheet(BuildContext context, ProductModel product) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _OfferSheet(product: product),
    ),
  );
}

class _OfferSheet extends StatefulWidget {
  final ProductModel product;
  const _OfferSheet({required this.product});
  @override
  State<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends State<_OfferSheet> {
  static const _percents = [10, 15, 20, 25, 30, 40, 50];
  // (تسمية، مدة)
  static const _durations = <(String, Duration)>[
    ('6 ساعات', Duration(hours: 6)),
    ('12 ساعة', Duration(hours: 12)),
    ('24 ساعة', Duration(hours: 24)),
    ('يومان', Duration(days: 2)),
    ('3 أيام', Duration(days: 3)),
    ('7 أيام', Duration(days: 7)),
  ];

  int _percent = 20;
  Duration _duration = const Duration(hours: 24);
  bool _custom = false;
  final _pctCtrl = TextEditingController();
  final _daysCtrl = TextEditingController(text: '0');
  final _hoursCtrl = TextEditingController(text: '12');
  bool _busy = false;
  ProductModel get _p => widget.product;

  @override
  void dispose() {
    _pctCtrl.dispose();
    _daysCtrl.dispose();
    _hoursCtrl.dispose();
    super.dispose();
  }

  Duration get _chosenDuration {
    if (!_custom) return _duration;
    final d = int.tryParse(_daysCtrl.text.trim()) ?? 0;
    final h = int.tryParse(_hoursCtrl.text.trim()) ?? 0;
    return Duration(days: d, hours: h);
  }

  String _fmtEnd(DateTime t) {
    final l = t.toLocal();
    return '${l.year}/${_two(l.month)}/${_two(l.day)} ${_two(l.hour)}:${_two(l.minute)}';
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  Future<void> _run(Future<void> Function() job, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e is ArgumentError ? '${e.message}' : 'تعذّر تنفيذ العملية. تحقق من الاتصال وحاول مجدداً.'),
        backgroundColor: context.colors.error,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = _p;
    final live = p.isOfferLive;
    final regular = p.regularPrice;
    final dur = _chosenDuration;
    final err = live ? null : OfferService.validate(percent: _percent, duration: dur);
    final tmp = ProductModel(
      id: p.id, name: p.name, description: '', price: regular, category: '', images: const [],
      stock: 0, sellerId: '', sellerName: '', createdAt: DateTime.now(),
      currencyCode: p.currencyCode, currencySymbol: p.currencySymbol,
      offerPercent: _percent, dealEndsAt: ServerClock.now().add(const Duration(days: 1)),
    );
    final newPrice = tmp.offerPriceFor(regular);

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 14),
            Row(children: [
              Icon(Icons.local_fire_department_rounded, color: c.error),
              const SizedBox(width: 6),
              Expanded(child: Text('عرض خاص بعدّاد تنازلي', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.textPrimary))),
            ]),
            const SizedBox(height: 4),
            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.textSecondary, fontSize: 12.5)),
            const SizedBox(height: 14),
            if (live) ..._liveSection(c, p) else ..._newSection(c, p, regular, newPrice, dur, err),
          ]),
        ),
      ),
    );
  }

  // ───────────── عرض فعّال: الحالة + تمديد + إنهاء ─────────────
  List<Widget> _liveSection(SougaColors c, ProductModel p) {
    final end = p.dealEndsAt!;
    return [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.success.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.success.withValues(alpha: 0.4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('العرض فعّال: خصم ${p.offerPercent}٪', style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary)),
          const SizedBox(height: 4),
          OfferTicker(
            endsAt: end,
            onExpired: () { if (mounted) setState(() {}); },
            builder: (_, r) => Text(
              'باقي ${r.days} ي ${_two(r.hours)}:${_two(r.minutes)}:${_two(r.seconds)}',
              textDirection: TextDirection.rtl,
              style: TextStyle(color: c.textSecondary, fontSize: 13),
            ),
          ),
          Text('ينتهي: ${_fmtEnd(end)}', style: TextStyle(color: c.textHint, fontSize: 12)),
          const SizedBox(height: 6),
          Text('السعر الآن ${formatMoney(p.price)} بدل ${formatMoney(p.regularPrice)} ${p.currencySymbol}',
              style: TextStyle(color: c.primary, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      ),
      const SizedBox(height: 12),
      Text('تمديد العرض', style: TextStyle(fontWeight: FontWeight.w700, color: c.textPrimary)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [
        for (final e in const [('+6 س', Duration(hours: 6)), ('+24 س', Duration(hours: 24)), ('+3 أيام', Duration(days: 3))])
          ActionChip(
            label: Text(e.$1),
            onPressed: _busy ? null : () => _run(() => OfferService.extend(p, e.$2), 'تم تمديد العرض'),
          ),
      ]),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: c.error, side: BorderSide(color: c.error)),
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('إنهاء العرض الآن'),
          onPressed: _busy ? null : () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (d) => AlertDialog(
                title: const Text('إنهاء العرض؟'),
                content: const Text('سيعود سعر المنتج العادي فوراً.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('رجوع')),
                  TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('إنهاء')),
                ],
              ),
            );
            if (ok == true) _run(() => OfferService.end(p.id), 'تم إنهاء العرض');
          },
        ),
      ),
    ];
  }

  // ───────────── عرض جديد ─────────────
  List<Widget> _newSection(SougaColors c, ProductModel p, double regular, double newPrice, Duration dur, String? err) {
    return [
      Text('نسبة الخصم', style: TextStyle(fontWeight: FontWeight.w700, color: c.textPrimary)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final v in _percents)
          ChoiceChip(
            label: Text('$v٪'),
            selected: _pctCtrl.text.isEmpty && _percent == v,
            onSelected: (_) => setState(() { _percent = v; _pctCtrl.clear(); }),
          ),
        SizedBox(
          width: 92,
          child: TextField(
            controller: _pctCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(isDense: true, hintText: 'نسبة أخرى', suffixText: '٪', border: OutlineInputBorder()),
            onChanged: (t) => setState(() { final n = int.tryParse(t.trim()); if (n != null) _percent = n; }),
          ),
        ),
      ]),
      const SizedBox(height: 14),
      Text('مدة العرض', style: TextStyle(fontWeight: FontWeight.w700, color: c.textPrimary)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final d in _durations)
          ChoiceChip(
            label: Text(d.$1),
            selected: !_custom && _duration == d.$2,
            onSelected: (_) => setState(() { _custom = false; _duration = d.$2; }),
          ),
        ChoiceChip(label: const Text('مدة مخصصة'), selected: _custom, onSelected: (_) => setState(() => _custom = true)),
      ]),
      if (_custom) ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: _daysCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'أيام', isDense: true, border: OutlineInputBorder()))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _hoursCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'ساعات', isDense: true, border: OutlineInputBorder()))),
        ]),
      ],
      const SizedBox(height: 14),
      // المعاينة
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('معاينة', style: TextStyle(color: c.textHint, fontSize: 11.5)),
          const SizedBox(height: 4),
          Row(children: [
            Text('${formatMoney(newPrice)} ${p.currencySymbol}', style: TextStyle(color: c.primary, fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(width: 8),
            Text(formatMoney(regular), style: TextStyle(color: c.textHint, decoration: TextDecoration.lineThrough)),
            const Spacer(),
            if (_percent >= 1 && _percent <= 90) OfferBadge(percent: _percent),
          ]),
          if (p.hasVariants)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('يُطبَّق الخصم على سعر كل خيار (السعر المعروض هو الأقل).', style: TextStyle(color: c.textSecondary, fontSize: 11.5)),
            ),
          if (err == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('ينتهي: ${_fmtEnd(ServerClock.now().add(dur))}', style: TextStyle(color: c.textSecondary, fontSize: 12)),
            ),
        ]),
      ),
      if (err != null) Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(err, style: TextStyle(color: c.error, fontSize: 12.5)),
      ),
      const SizedBox(height: 8),
      Text('يتحقق الخادم من العرض عند كل طلب، وينتهي تلقائياً بانتهاء المدة ويعود السعر العادي.',
          style: TextStyle(color: c.textHint, fontSize: 11.5)),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: c.error, padding: const EdgeInsets.symmetric(vertical: 14)),
          icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.rocket_launch_rounded),
          label: const Text('تفعيل العرض الآن'),
          onPressed: (_busy || err != null) ? null : () => _run(() async {
            await OfferService.start(p.id, percent: _percent, duration: dur);
          }, 'تم تفعيل العرض 🔥'),
        ),
      ),
    ];
  }
}
