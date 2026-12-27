// lib/screens/admin/admin_fx_screen.dart
//
// شاشة المشرف: أسعار صرف الريال اليمني (قديم/جديد) مقابل 1 ريال سعودي.
// لا يوجد مصدر عام موثوق لهذين السعرين، فيُدخلهما المشرف من سعر السوق الفعلي؛ ويُختم كل تغيير
// بالوقت ويُسجَّل في fx_history على الخادم. إن مضى أكثر من FxService.manualMaxAge بلا تحديث
// يرفض التطبيق التحويل من/إلى هذه العملة (حماية من أسعار قديمة). باقي العملات تتحدث تلقائياً.
import 'package:flutter/material.dart';
import '../../services/fx_service.dart';
import '../../utils/app_colors.dart';

class AdminFxScreen extends StatefulWidget {
  const AdminFxScreen({super.key});
  @override
  State<AdminFxScreen> createState() => _AdminFxScreenState();
}

class _AdminFxScreenState extends State<AdminFxScreen> {
  final _ctrls = {'YERN': TextEditingController(), 'YERO': TextEditingController()};
  Map<String, ({double perSar, DateTime? at})> _cur = {};
  bool _loading = true;
  String? _busy;

  static const _names = {'YERN': 'الريال اليمني الجديد', 'YERO': 'الريال اليمني القديم'};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final m = await FxService.manualRates();
      if (!mounted) return;
      setState(() {
        _cur = m;
        for (final e in m.entries) {
          _ctrls[e.key]!.text = e.value.perSar.toString();
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _age(DateTime? t) {
    if (t == null) return 'غير مضبوط';
    final d = DateTime.now().difference(t);
    final stale = d > FxService.manualMaxAge;
    final s = d.inHours < 1 ? 'قبل دقائق' : d.inDays < 1 ? 'قبل ${d.inHours} ساعة' : 'قبل ${d.inDays} يوم';
    return stale ? '$s — قديم، التحويل متوقف' : s;
  }

  Future<void> _save(String code) async {
    final v = double.tryParse(_ctrls[code]!.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) {
      _snack('أدخل رقماً صحيحاً.');
      return;
    }
    setState(() => _busy = code);
    try {
      try {
        await FxService.setManual(code, v);
      } on FxManualException catch (e) {
        if (!e.needsConfirm) rethrow;
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('تغيير كبير'),
            content: Text(e.message),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('رجوع')),
              TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('تأكيد')),
            ],
          ),
        );
        if (ok != true) return;
        await FxService.setManual(code, v, confirm: true);
      }
      _snack('تم حفظ السعر ✅');
      await _load();
    } on FxException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('تعذّر الحفظ. تحقق من الاتصال.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('أسعار صرف الريال اليمني')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text(
                'أدخل عدد الريالات اليمنية مقابل 1 ريال سعودي من سعر السوق الفعلي. '
                'تعتمد عليه ميزة «المصارفة» عند تحويل أسعار المنتجات. حدّثه كلما تغيّر الصرف '
                '(ويتوقف التحويل تلقائياً إن مرّت ${FxService.manualMaxAge.inDays} يوماً بلا تحديث). '
                'العملات الأخرى (دولار، يورو…) تُحدَّث تلقائياً من مصادر عامة.',
                style: TextStyle(color: c.textSecondary, height: 1.6, fontSize: 13),
              ),
              const SizedBox(height: 14),
              for (final code in const ['YERN', 'YERO'])
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_names[code]} ($code)', style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text('آخر تحديث: ${_age(_cur[code]?.at)}', style: TextStyle(color: c.textHint, fontSize: 12)),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _ctrls[code],
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            textDirection: TextDirection.ltr,
                            decoration: const InputDecoration(labelText: 'ريال يمني لكل 1 ريال سعودي', border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: _busy != null ? null : () => _save(code),
                          child: _busy == code
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('حفظ'),
                        ),
                      ]),
                    ]),
                  ),
                ),
            ]),
    );
  }
}
