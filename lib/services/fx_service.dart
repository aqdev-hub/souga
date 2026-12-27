// lib/services/fx_service.dart
//
// «المصارفة»: تحويل أسعار المنتج بين العملات بأسعار صرف حقيقية متجددة.
//
// المصدر والضمانات (لا أرقام ثابتة في التطبيق إطلاقاً):
//   • مستند Firestore ‏`app_config/fx` يكتبه الخادم فقط (fx.js): rates بالنسبة إلى 1 ريال سعودي،
//     يُحدَّث من مصادر عامة (open.er-api.com ثم fawazahmed0، أو exchangerate-api عند ضبط FX_API_KEY)،
//     والتطبيق يطلب `POST /fx/refresh` إن كانت الأسعار أقدم من [staleAfter].
//   • الريال اليمني (قديم YERO / جديد YERN): لا يوجد مصدر عام موثوق لسعر صرفه في السوق، فيحدّده
//     مشرف سوجا يدوياً (`manual.{YERN|YERO}.perSar` = عدد الريالات اليمنية مقابل 1 ريال سعودي) مع
//     ختم وقت. يُمنع التحويل من/إلى ريال يمني إن كان سعره غير مضبوط أو أقدم من [manualMaxAge].
//   • الكود القديم YER (غير محدد النوع) لا يُحوَّل منه أبداً: قيمته مجهولة فلا نخمّن.
//   • يُظهر المصدر ووقت التحديث للبائع قبل التطبيق ويعرض معاينة قبل أي تغيير.
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'api_client.dart';

class FxException implements Exception {
  final String message;
  FxException(this.message);
  @override
  String toString() => message;
}

/// نتيجة تقدير سعر الصرف بين عملتين.
class FxQuote {
  final String from, to;
  /// عدد وحدات [to] مقابل وحدة واحدة من [from].
  final double rate;
  final String source;
  final DateTime? asOf;
  const FxQuote(this.from, this.to, this.rate, this.source, this.asOf);

  double convert(double v) => v * rate;

  /// تقريب موحّد: YER* أعداد صحيحة، وغيره خانتان (نفس قاعدة offer.js).
  static double round(String code, double v) => code.toUpperCase().startsWith('YER')
      ? v.roundToDouble()
      : (v * 100).roundToDouble() / 100;
}

class FxService {
  FxService._();

  static const Duration staleAfter = Duration(hours: 12);
  static const Duration manualMaxAge = Duration(days: 14);
  static const _yemeni = {'YERN', 'YERO'};

  static Map<String, dynamic>? _doc;
  static DateTime? _docAt;

  static DocumentReference<Map<String, dynamic>> get _ref =>
      FirebaseFirestore.instance.collection('app_config').doc('fx');

  static DateTime? _ts(dynamic v) => v is Timestamp ? v.toDate() : null;

  /// يقرأ المستند (مع تحديث الخادم إن لزم). [force] يتجاوز ذاكرة التخزين المؤقت.
  static Future<Map<String, dynamic>> load({bool force = false}) async {
    if (!force && _doc != null && _docAt != null && DateTime.now().difference(_docAt!) < const Duration(minutes: 5)) {
      return _doc!;
    }
    var snap = await _ref.get();
    var d = snap.data() ?? <String, dynamic>{};
    final fetched = _ts(d['ratesFetchedAt']);
    final stale = fetched == null || DateTime.now().difference(fetched) > staleAfter;
    if (stale || force) {
      try {
        final res = await http
            .post(Uri.parse('${ApiClient.serverBaseUrl}/fx/refresh'), headers: await ApiClient.authHeaders())
            .timeout(const Duration(seconds: 25));
        if (res.statusCode == 200) {
          snap = await _ref.get();
          d = snap.data() ?? d;
        }
      } catch (_) {/* نكمل بآخر أسعار محفوظة إن وُجدت — وتُعرض أعمارها صراحةً */}
    }
    _doc = d;
    _docAt = DateTime.now();
    return d;
  }

  /// وحدات [code] مقابل 1 ريال سعودي، مع المصدر والوقت. يرمي [FxException] برسالة عربية واضحة.
  static ({double perSar, String source, DateTime? at}) _perSar(Map<String, dynamic> d, String code) {
    final c = code.toUpperCase();
    if (c == 'SAR') return (perSar: 1.0, source: 'ثابت', at: null);
    if (c == 'YER') {
      throw FxException('الريال اليمني «غير محدد النوع» لا يمكن تحويله. اختر قديم أو جديد أولاً.');
    }
    if (_yemeni.contains(c)) {
      final m = (d['manual'] is Map) ? (d['manual'] as Map)[c] : null;
      final v = (m is Map && m['perSar'] is num) ? (m['perSar'] as num).toDouble() : 0.0;
      if (v <= 0) throw FxException('سعر صرف ${c == 'YERN' ? 'الريال اليمني الجديد' : 'الريال اليمني القديم'} لم يُحدَّد بعد من إدارة سوجا.');
      final at = m is Map ? _ts(m['at']) : null;
      if (at == null || DateTime.now().difference(at) > manualMaxAge) {
        throw FxException('سعر صرف ${c == 'YERN' ? 'الريال اليمني الجديد' : 'الريال اليمني القديم'} قديم (أكثر من ${manualMaxAge.inDays} يوماً). ننتظر تحديثه من الإدارة حفاظاً على دقة التحويل.');
      }
      return (perSar: v, source: 'سعر تحدّده إدارة سوجا', at: at);
    }
    final rates = (d['rates'] is Map) ? d['rates'] as Map : const {};
    final v = rates[c];
    if (v is! num || v <= 0) throw FxException('لا يتوفر سعر صرف حالي للعملة $c.');
    final fetched = _ts(d['ratesAt']) ?? _ts(d['ratesFetchedAt']);
    return (perSar: v.toDouble(), source: (d['source'] ?? 'مصدر عام').toString(), at: fetched);
  }

  /// سعر صرف [from] → [to] حالياً.
  static Future<FxQuote> quote(String from, String to) async {
    final f = from.toUpperCase(), t = to.toUpperCase();
    if (f == t) return FxQuote(f, t, 1, '—', null);
    final d = await load();
    final a = _perSar(d, f);
    final b = _perSar(d, t);
    // 1 وحدة من f = (1 / a.perSar) ريال سعودي = (b.perSar / a.perSar) وحدة من t
    final rate = b.perSar / a.perSar;
    // أقدم الوقتين هو عمر السعر الفعلي
    final times = [a.at, b.at].whereType<DateTime>().toList()..sort();
    final src = {a.source, b.source}.where((s) => s != 'ثابت').join(' + ');
    return FxQuote(f, t, rate, src.isEmpty ? '—' : src, times.isEmpty ? null : times.first);
  }

  // ─────────────── للمشرف ───────────────

  /// الأسعار اليدوية الحالية للعرض في شاشة الإدارة.
  static Future<Map<String, ({double perSar, DateTime? at})>> manualRates() async {
    final snap = await _ref.get();
    final d = snap.data() ?? {};
    final out = <String, ({double perSar, DateTime? at})>{};
    final m = d['manual'];
    for (final c in _yemeni) {
      final e = m is Map ? m[c] : null;
      if (e is Map && e['perSar'] is num) out[c] = (perSar: (e['perSar'] as num).toDouble(), at: _ts(e['at']));
    }
    return out;
  }

  /// يضبط سعر ريال يمني (عدد الريالات اليمنية مقابل 1 ريال سعودي). [confirm] لتجاوز حماية القفزة >30٪.
  static Future<void> setManual(String code, double perSar, {bool confirm = false}) async {
    final res = await http
        .post(Uri.parse('${ApiClient.serverBaseUrl}/admin/fx/manual'),
            headers: await ApiClient.authHeaders(),
            body: jsonEncode({'code': code, 'perSar': perSar, if (confirm) 'confirm': true}))
        .timeout(const Duration(seconds: 25));
    if (res.statusCode == 200) {
      _doc = null;
      return;
    }
    String msg = ApiClient.friendlyAuthError(res.statusCode);
    String? err;
    try {
      final j = jsonDecode(res.body) as Map;
      err = j['error']?.toString();
      if (j['message'] != null) msg = j['message'].toString();
    } catch (_) {}
    throw FxManualException(msg, needsConfirm: err == 'big_change');
  }
}

class FxManualException extends FxException {
  final bool needsConfirm;
  FxManualException(super.message, {this.needsConfirm = false});
}
