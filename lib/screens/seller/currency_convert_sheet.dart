// lib/screens/seller/currency_convert_sheet.dart
//
// ورقة «المصارفة»: عند تغيير عملة منتج لديه أسعار، نسأل البائع هل يحوّل الأسعار بسعر الصرف
// الحقيقي الحالي أم يغيّر الرمز فقط. نعرض السعر والمصدر وعمر السعر ومعاينة قبل التطبيق.
// الحساب والتقريب في FxService/FxQuote؛ التطبيق في AddEditProductController.convertPricesTo.
import 'package:flutter/material.dart';
import '../../controllers/add_edit_product_controller.dart';
import '../../services/fx_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/currencies.dart';

/// يعيد true إذا عالج الاختيار (حوّل أو غيّر العملة)، false إن ألغى البائع.
Future<bool> askAndConvertCurrency(
    BuildContext context, AddEditProductController c, SougaCurrency target) async {
  final from = c.selectedCurrency;
  if (from.code == target.code) return true;
  if (!c.hasConvertiblePrices) {
    c.setCurrency(target);
    return true;
  }
  final choice = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ConvertSheet(controller: c, from: from, to: target),
  );
  if (choice == 'convert') return true;
  if (choice == 'symbol') {
    c.setCurrency(target);
    return true;
  }
  return false;
}

class _ConvertSheet extends StatefulWidget {
  final AddEditProductController controller;
  final SougaCurrency from, to;
  const _ConvertSheet({required this.controller, required this.from, required this.to});
  @override
  State<_ConvertSheet> createState() => _ConvertSheetState();
}

class _ConvertSheetState extends State<_ConvertSheet> {
  FxQuote? _q;
  String? _err;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _err = null; });
    try {
      final q = await FxService.quote(widget.from.code, widget.to.code);
      if (!mounted) return;
      setState(() { _q = q; _loading = false; });
    } on FxException catch (e) {
      if (!mounted) return;
      setState(() { _err = e.message; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _err = 'تعذّر جلب سعر الصرف. تحقق من الاتصال وحاول مجدداً.'; _loading = false; });
    }
  }

  String _age(DateTime? t) {
    if (t == null) return '—';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 2) return 'الآن';
    if (d.inHours < 1) return 'قبل ${d.inMinutes} دقيقة';
    if (d.inDays < 1) return 'قبل ${d.inHours} ساعة';
    return 'قبل ${d.inDays} يوم';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ctl = widget.controller;
    final q = _q;
    final price = double.tryParse(ctl.priceCtrl.text.trim()) ?? 0;
    final samplePrice = price > 0
        ? price
        : (ctl.variantDrafts.where((d) => d.price > 0).map((d) => d.price).fold<double>(0, (a, b) => a == 0 || b < a ? b : a));

    return Container(
      decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 14),
            Text('تغيير العملة إلى ${widget.to.name}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.textPrimary)),
            const SizedBox(height: 4),
            Text('هل تحوّل أسعار المنتج بسعر الصرف الحالي؟', style: TextStyle(color: c.textSecondary, fontSize: 13)),
            const SizedBox(height: 14),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
            else if (_err != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: c.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.warning.withValues(alpha: 0.5))),
                child: Text(_err!, style: TextStyle(color: c.textPrimary, fontSize: 13, height: 1.5)),
              )
            else if (q != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('1 ${widget.from.code} = ${formatMoney(double.parse(q.rate.toStringAsFixed(q.rate < 1 ? 6 : 4)))} ${widget.to.code}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary, fontSize: 14.5)),
                  const SizedBox(height: 4),
                  Text('المصدر: ${q.source} • آخر تحديث: ${_age(q.asOf)}', style: TextStyle(color: c.textSecondary, fontSize: 12)),
                  if (samplePrice > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      'مثال: ${formatMoney(samplePrice)} ${widget.from.symbol}  ←  ${formatMoney(FxQuote.round(widget.to.code, q.convert(samplePrice)))} ${widget.to.symbol}',
                      style: TextStyle(color: c.primary, fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: 6),
              Text('يشمل: السعر، السعر قبل الخصم، رسوم الشحن، وأسعار الخيارات. الأسعار تتغير مع السوق، فراجعها قبل الحفظ.',
                  style: TextStyle(color: c.textHint, fontSize: 11.5)),
            ],
            const SizedBox(height: 14),
            if (q != null)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.currency_exchange_rounded),
                  label: const Text('تحويل الأسعار'),
                  onPressed: () {
                    ctl.convertPricesTo(widget.to, q);
                    Navigator.pop(context, 'convert');
                  },
                ),
              ),
            if (_err != null)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(icon: const Icon(Icons.refresh_rounded), label: const Text('إعادة المحاولة'), onPressed: _load),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, 'symbol'),
                child: const Text('تغيير العملة فقط (دون تحويل الأرقام)'),
              ),
            ),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ]),
        ),
      ),
    );
  }
}
