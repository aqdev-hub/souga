// lib/services/purchase_guide_flow.dart
//
// ✅ منسّق إرشاد الشراء عبر الشاشات. يبدأ عندما يحاول المشتري الشراء/الإضافة للسلة
// دون اختيار خيار، ويستمر (تبويب السلة ← إتمام الطلب ← حقول الدفع ← تأكيد) حتى
// نجاح الطلب. في الذاكرة فقط (لا يُحفظ ولا يلمس أي بيانات).
// يتوقف تلقائياً: عند نجاح الطلب، أو عند تفريغ السلة، أو بعد 15 دقيقة.

import 'package:flutter/foundation.dart';

class PurchaseGuideFlow extends ChangeNotifier {
  PurchaseGuideFlow._();
  static final PurchaseGuideFlow instance = PurchaseGuideFlow._();

  static const Duration _ttl = Duration(minutes: 15);
  DateTime? _startedAt;

  bool get running {
    final s = _startedAt;
    if (s == null) return false;
    if (DateTime.now().difference(s) > _ttl) {
      _startedAt = null; // انتهت المهلة؛ يُنظَّف بصمت عند القراءة التالية
      return false;
    }
    return true;
  }

  void start() {
    _startedAt = DateTime.now();
    notifyListeners();
  }

  void stop() {
    if (_startedAt == null) return;
    _startedAt = null;
    notifyListeners();
  }
}
