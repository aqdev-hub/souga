// lib/services/home_feed_service.dart
//
// تغذية الشاشة الرئيسية بطلب واحد مُخزَّن مؤقتاً بدل 5 مستمعين حيّين (snapshots):
//   • قراءة واحدة (get) لأحدث 80 منتجاً في التصنيف ثم اشتقاق الأقسام محلياً:
//     الأحدث / الأعلى تقييماً / الأكثر تقييماً (شعبية) / عروض اليوم
//   • كاش في الذاكرة 3 دقائق لكل تصنيف + منع تكرار الطلب الجاري
//   • لا يحتاج فهارس Firestore مركّبة إضافية (ترتيب createdAt فقط)
// الحداثة: سحب للتحديث (force) أو انتهاء المدة.

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product_model.dart';

class HomeFeed {
  final List<ProductModel> newest;
  final List<ProductModel> topRated;
  final List<ProductModel> popular;
  /// «عروض اليوم»: خصم ثابت (سعر قبل الخصم) — بلا عدّاد.
  final List<ProductModel> deals;
  /// «العروض الخاصة»: خصم بنسبة + عدّاد تنازلي فعّال (الأقرب انتهاءً أولاً).
  final List<ProductModel> offers;
  const HomeFeed({
    required this.newest, required this.topRated,
    required this.popular, required this.deals,
    this.offers = const [],
  });
  bool get isEmpty => newest.isEmpty;
}

class _Entry {
  final DateTime at;
  final Future<HomeFeed> future;
  _Entry(this.at, this.future);
}

class HomeFeedService {
  HomeFeedService._();

  static const int _fetchSize = 80;
  static const Duration _ttl = Duration(minutes: 3);
  static final Map<String, _Entry> _cache = {};

  static Future<HomeFeed> load(String category, {bool force = false}) {
    final hit = _cache[category];
    if (!force && hit != null && DateTime.now().difference(hit.at) < _ttl) {
      return hit.future;
    }
    final f = _fetch(category);
    _cache[category] = _Entry(DateTime.now(), f);
    // فشل الطلب لا يُخزَّن (تُعاد المحاولة في الطلب التالي)
    f.catchError((_) { _cache.remove(category); return const HomeFeed(newest: [], topRated: [], popular: [], deals: []); });
    return f;
  }

  static void invalidate() => _cache.clear();

  static Query _base(String category) {
    Query q = FirebaseFirestore.instance.collection('products');
    if (category.isNotEmpty) q = q.where('category', isEqualTo: category);
    return q.orderBy('createdAt', descending: true);
  }

  static Future<HomeFeed> _fetch(String category) async {
    final snap = await _base(category).limit(_fetchSize).get();
    return _build(snap);
  }

  static HomeFeed _build(QuerySnapshot snap, {bool newestOnly = false}) {
    final all = snap.docs
        .map((d) => ProductModel.fromMap(d.data() as Map<String, dynamic>, d.id))
        .toList();
    if (newestOnly) {
      return HomeFeed(newest: all.take(10).toList(), topRated: const [], popular: const [], deals: const [],
          offers: _offersOf(all));
    }
    final top = all.where((p) => p.rating > 0).toList()
      ..sort((a, b) {
        final c = b.rating.compareTo(a.rating);
        return c != 0 ? c : b.reviewCount.compareTo(a.reviewCount);
      });
    final pop = all.where((p) => p.reviewCount > 0).toList()
      ..sort((a, b) => b.reviewCount.compareTo(a.reviewCount));

    return HomeFeed(
      newest:   all.take(10).toList(),
      topRated: top.take(8).toList(),
      popular:  pop.take(8).toList(),
      // عروض اليوم = خصم ثابت فقط؛ ما كان عرضاً خاصاً فعّالاً يظهر في قسمه (لا تكرار).
      deals:    all.where((p) => p.hasClassicDiscount && !p.isOfferLive).take(10).toList(),
      offers:   _offersOf(all),
    );
  }

  static List<ProductModel> _offersOf(List<ProductModel> all) =>
      (all.where((p) => p.isOfferLive).toList()
            ..sort((a, b) => a.dealEndsAt!.compareTo(b.dealEndsAt!)))
          .take(12)
          .toList();

  // ─── تسريع الإقلاع: عرض مرحلي ───────────────────────────────────────────
  // 1) كاش Firestore المحلي (فوري من التشغيل الثاني فصاعداً)
  // 2) أحدث 12 منتجاً فقط من السيرفر (طلب صغير سريع) — هي نفسها الصفحة الأولى للشبكة
  // 3) الـ 80 كاملة لاشتقاق بقية الأقسام
  // الطلب الكبير لا يبدأ قبل انتهاء الصغير كي لا يتزاحما على الاتصال.
  static const int firstPageSize = 12;
  static Future<QuerySnapshot>? _quick;
  static DateTime? _quickAt;

  /// الصفحة الأولى (بلا تصنيف). يُستدعى مبكراً من main ويُعاد استخدامه.
  static Future<QuerySnapshot> firstPage({bool force = false}) {
    final at = _quickAt;
    if (!force && _quick != null && at != null && DateTime.now().difference(at) < const Duration(seconds: 45)) {
      return _quick!;
    }
    _quickAt = DateTime.now();
    final f = _base('').limit(firstPageSize).get();
    f.catchError((_) { _quick = null; return f; });
    return _quick = f;
  }

  /// تسخين من main: صفحة أولى ثم الـ 80 بالتتابع.
  static void prefetch() {
    firstPage().then((_) { load(''); }).catchError((_) {});
  }

  /// نتيجة الكاش المحلي للصفحة الأولى (null إن لم يوجد).
  static Future<QuerySnapshot?> cachedFirstPage(String category) async {
    try {
      final q = await _base(category).limit(firstPageSize).get(const GetOptions(source: Source.cache));
      return q.docs.isEmpty ? null : q;
    } catch (_) { return null; }
  }

  static Stream<HomeFeed> stream(String category, {bool force = false}) async* {
    var shown = false;
    if (!force) {
      try {
        final c = await _base(category).limit(_fetchSize).get(const GetOptions(source: Source.cache));
        if (c.docs.isNotEmpty) { shown = true; yield _build(c); }
      } catch (_) {}
    }
    final hit = _cache[category];
    final fullReady = !force && hit != null && DateTime.now().difference(hit.at) < _ttl;
    if (!shown && !fullReady) {
      try {
        final q = category.isEmpty ? await firstPage() : await _base(category).limit(firstPageSize).get();
        if (q.docs.isNotEmpty) yield _build(q, newestOnly: true);
      } catch (_) {}
    }
    yield await load(category, force: force);
  }
}
