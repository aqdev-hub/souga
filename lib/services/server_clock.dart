// lib/services/server_clock.dart
//
// ساعة الخادم للعدّاد التنازلي في «العرض الخاص».
//
// لماذا؟ لو اعتمد العدّاد على ساعة الجهاز لاستطاع المستخدم تقديمها/تأخيرها فيرى
// العرض باقياً (أو منتهياً) بخلاف الواقع. نهاية العرض تُحسم على الخادم عند الطلب
// (orders.js ← offer.js)، والعميل هنا يعرض فقط، فنقيس فرق الساعتين مرة واحدة
// (offset = وقت الخادم − وقت الجهاز) ونطبّقه على كل قراءة لاحقة.
//
// السلوك عند الفشل (لا شبكة / الخادم نائم): offset = 0 أي ساعة الجهاز، ويُعاد المحاولة لاحقاً
// بصمت؛ لا يتعطل أي شيء، والخادم يبقى الحَكَم النهائي على السعر.
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_client.dart';

class ServerClock {
  ServerClock._();

  static Duration _offset = Duration.zero;
  static bool _synced = false;
  static DateTime? _lastTry;

  /// الوقت الحالي بتوقيت الخادم (تقريباً — بدقة زمن الرحلة الشبكية).
  static DateTime now() => DateTime.now().add(_offset);

  static bool get isSynced => _synced;

  /// يضبط الفرق مع الخادم. آمن للاستدعاء المتكرر: لا يعيد المحاولة أكثر من مرة كل دقيقة
  /// إن لم ينجح، ولا يعيد المزامنة قبل 30 دقيقة بعد نجاح.
  static Future<void> sync({bool force = false}) async {
    final last = _lastTry;
    if (!force && last != null) {
      final gap = DateTime.now().difference(last);
      if (gap < (_synced ? const Duration(minutes: 30) : const Duration(minutes: 1))) return;
    }
    _lastTry = DateTime.now();
    try {
      final t0 = DateTime.now();
      final res = await http
          .get(Uri.parse('${ApiClient.serverBaseUrl}/time'))
          .timeout(const Duration(seconds: 8));
      final t1 = DateTime.now();
      if (res.statusCode != 200) return;
      final ms = (jsonDecode(res.body) as Map)['now'];
      if (ms is! num) return;
      // نفترض أن الرد وصل في منتصف زمن الرحلة.
      final mid = t0.add(Duration(microseconds: t1.difference(t0).inMicroseconds ~/ 2));
      _offset = DateTime.fromMillisecondsSinceEpoch(ms.toInt()).difference(mid);
      _synced = true;
    } catch (_) {/* صامت: نبقى على ساعة الجهاز */}
  }

  /// للاختبارات فقط.
  static void debugSetOffset(Duration d) {
    _offset = d;
    _synced = true;
  }
}
