// lib/models/cart_model.dart

import '../services/server_clock.dart';
import '../utils/currencies.dart' show normalizeCurrencySymbol;

class CartItem {
  final String productId;
  final String name;
  // ✅ Snapshot: سعر الوحدة الفعلي وقت الإضافة إلى السلة — سواء كان سعر
  // المنتج الأساسي (منتج تقليدي بلا متغيرات) أو سعر التركيبة (variant)
  // المختارة تحديداً. لا يُعاد حسابه أو ربطه حياً بالمنتج/التركيبة بعد
  // الإضافة — يبقى ثابتاً حتى لو تغيّر سعر المنتج لاحقاً في Firestore،
  // تماماً كما هو مطلوب لسلامة عرض السلة.
  final double _price;
  int quantity;
  final String image;
  final String sellerId;
  final String sellerName;
  final String currencySymbol;  // ✅ عملة المنتج الأصلية
  final String currencyCode;

  // ═══════════════════════════════════════════════════════════════════
  //  ✅ Variant-aware Cart — Universal Product Engine
  //  كلاهما null لمنتج تقليدي بلا متغيرات (السلوك القديم كما هو تماماً،
  //  توافق خلفي كامل — أي CartItem محفوظ سابقاً في SharedPreferences
  //  يُقرأ بلا أي مشكلة، الحقلان الجديدان يُصبحان null تلقائياً).
  // ═══════════════════════════════════════════════════════════════════

  /// معرّف التركيبة المختارة (= ProductVariantModel.id/sku وقت الإضافة).
  /// يُستخدَم كجزء من "المفتاح المنطقي" لسطر السلة في CartProvider، حتى لا
  /// يختلط "قميص أحمر S" مع "قميص أزرق XL" كسطر واحد بالخطأ.
  final String? variantId;

  /// Snapshot جاهز للعرض فقط — تسميات عربية وليست معرّفات (مثال:
  /// {'اللون': 'أحمر', 'المقاس': 'XL'})؛ عمداً تسميات وليست ids حتى لا
  /// يتأثر عرض عنصر في السلة بأي تعديل/حذف لاحق على تعريف الخاصية نفسها.
  final Map<String, String>? variantOptionValues;

  /// السعر قبل الخصم وقت الإضافة — للعرض (شطب) فقط، ولا يدخل في أي حساب.
  /// null = لا خصم (وكل عنصر قديم محفوظ يُقرأ هكذا).
  final double? _originalPrice;

  /// ✅ العرض الخاص: إن أُضيف المنتج أثناء عرض فعّال فهذان يحفظان نهاية العرض
  /// والسعر العادي، فإذا انتهى العرض والسلة ما زالت مفتوحة عاد [price] تلقائياً
  /// للسعر العادي (بساعة الخادم) بدل أن يرى العميل سعراً قديماً ثم يُفاجأ عند الطلب.
  /// كلاهما null لأي عنصر قديم → السلوك القديم كما هو.
  final DateTime? offerEndsAt;
  final double? regularPrice;

  /// رسوم شحن المنتج وقت الإضافة (تقدير للعرض فقط — السيرفر هو الحَكَم عند الطلب).
  /// null = الرسم الافتراضي للعملة.
  final double? shippingFee;

  CartItem({
    required this.productId,
    required this.name,
    required double price,
    required this.quantity,
    required this.image,
    required this.sellerId,
    required this.sellerName,
    this.currencySymbol = 'RS',
    this.currencyCode   = 'SAR',
    this.variantId,
    this.variantOptionValues,
    double? originalPrice,
    this.shippingFee,
    this.offerEndsAt,
    this.regularPrice,
  })  : _price = price,
        _originalPrice = originalPrice;

  /// هل انتهى عرض هذا السطر؟
  bool get offerExpired =>
      offerEndsAt != null && regularPrice != null && !ServerClock.now().isBefore(offerEndsAt!);

  /// سعر الوحدة الحالي: سعر العرض ما دام فعّالاً، وإلا السعر العادي.
  double get price => offerExpired ? regularPrice! : _price;

  /// السعر المشطوب (للعرض فقط) — يختفي عند انتهاء العرض.
  double? get originalPrice => offerExpired ? null : _originalPrice;

  double get total => price * quantity;

  bool get hasDiscount => originalPrice != null && originalPrice! > price;

  /// هل هذا السطر يخص منتجاً بمتغيرات؟ (تسهيل قراءة بدل `variantId != null` مباشرة)
  bool get hasVariant => variantId != null;

  factory CartItem.fromMap(Map<String, dynamic> map) {
    return CartItem(
      productId:      map['productId']      ?? '',
      name:           map['name']           ?? '',
      price:          (map['price']         ?? 0).toDouble(),
      quantity:       map['quantity']       ?? 1,
      image:          map['image']          ?? '',
      sellerId:       map['sellerId']       ?? '',
      sellerName:     map['sellerName']     ?? '',
      currencySymbol: normalizeCurrencySymbol(
          (map['currencyCode'] ?? 'SAR').toString(), (map['currencySymbol'] ?? 'RS').toString()),
      currencyCode:   map['currencyCode']   ?? 'SAR',
      variantId: (map['variantId'] as String?)?.trim().isNotEmpty == true
          ? map['variantId'] as String
          : null,
      variantOptionValues: map['variantOptionValues'] != null
          ? Map<String, String>.from(map['variantOptionValues'] as Map)
          : null,
      shippingFee: (map['shippingFee'] is num && (map['shippingFee'] as num) >= 0) ? (map['shippingFee'] as num).toDouble() : null,
      originalPrice: (map['originalPrice'] is num) ? (map['originalPrice'] as num).toDouble() : null,
      offerEndsAt: (map['offerEndsAt'] is num)
          ? DateTime.fromMillisecondsSinceEpoch((map['offerEndsAt'] as num).toInt())
          : null,
      regularPrice: (map['regularPrice'] is num) ? (map['regularPrice'] as num).toDouble() : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'productId':      productId,
      'name':           name,
      'price':          _price,
      'quantity':       quantity,
      'image':          image,
      'sellerId':       sellerId,
      'sellerName':     sellerName,
      'currencySymbol': currencySymbol,
      'currencyCode':   currencyCode,
      if (variantId != null) 'variantId': variantId,
      if (variantOptionValues != null) 'variantOptionValues': variantOptionValues,
      if (_originalPrice != null) 'originalPrice': _originalPrice,
      if (shippingFee != null) 'shippingFee': shippingFee,
      if (offerEndsAt != null) 'offerEndsAt': offerEndsAt!.millisecondsSinceEpoch,
      if (regularPrice != null) 'regularPrice': regularPrice,
    };
  }
}
