// lib/services/offer_service.dart
//
// كتابة/إنهاء «العرض الخاص» على مستند المنتج. لا يوجد نظام موازٍ: نفس الحقل القديم
// dealEndsAt + حقلان جديدان (offerPercent, offerStartsAt). التسعير الفعلي يحسبه
// ProductModel في العميل وoffer.js في الخادم بنفس القاعدة (السعر المخزَّن يبقى العادي).
//
// الأمان: قواعد Firestore الحالية تسمح لصاحب المنتج بكتابة حقوله؛ ولا يمكن للتلاعب هنا
// خفض السعر بأكثر من 90٪ لأن الخادم يتجاهل أي نسبة خارج 1..90 (offer.js). ولأن الخادم يعيد
// التسعير عند الطلب، فتعديل العميل لا يمنح خصماً خارج هذه القاعدة.
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product_model.dart';
import 'server_clock.dart';

class OfferService {
  OfferService._();

  static const Duration minDuration = Duration(minutes: 10);
  static const Duration maxDuration = Duration(days: 30);

  /// رسالة خطأ عربية أو null إن كانت المدخلات صالحة.
  static String? validate({required int percent, required Duration duration}) {
    if (percent < ProductModel.kMinOfferPercent || percent > ProductModel.kMaxOfferPercent) {
      return 'نسبة الخصم بين ${ProductModel.kMinOfferPercent}٪ و${ProductModel.kMaxOfferPercent}٪.';
    }
    if (duration < minDuration) return 'أقل مدة للعرض 10 دقائق.';
    if (duration > maxDuration) return 'أقصى مدة للعرض 30 يوماً.';
    return null;
  }

  /// يبدأ عرضاً الآن لمدة [duration] (بساعة الخادم). يستبدل أي عرض سابق.
  static Future<DateTime> start(String productId, {required int percent, required Duration duration}) async {
    final err = validate(percent: percent, duration: duration);
    if (err != null) throw ArgumentError(err);
    await ServerClock.sync(force: true);
    final now = ServerClock.now();
    final end = now.add(duration);
    await FirebaseFirestore.instance.collection('products').doc(productId).update({
      'offerPercent': percent,
      'offerStartsAt': Timestamp.fromDate(now),
      'dealEndsAt': Timestamp.fromDate(end),
    });
    return end;
  }

  /// يمدّد عرضاً فعّالاً بمقدار [extra] (لا يتجاوز 30 يوماً من الآن).
  static Future<DateTime> extend(ProductModel p, Duration extra) async {
    final cur = p.dealEndsAt;
    if (cur == null || !p.isOfferLive) throw StateError('لا يوجد عرض فعّال للتمديد.');
    var end = cur.add(extra);
    final cap = ServerClock.now().add(maxDuration);
    if (end.isAfter(cap)) end = cap;
    await FirebaseFirestore.instance
        .collection('products')
        .doc(p.id)
        .update({'dealEndsAt': Timestamp.fromDate(end)});
    return end;
  }

  /// ينهي العرض فوراً: يحذف حقوله فيعود السعر العادي المخزَّن.
  static Future<void> end(String productId) async {
    await FirebaseFirestore.instance.collection('products').doc(productId).update({
      'offerPercent': FieldValue.delete(),
      'offerStartsAt': FieldValue.delete(),
      'dealEndsAt': FieldValue.delete(),
    });
  }
}
