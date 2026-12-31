// lib/models/product_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/currencies.dart' show normalizeCurrencySymbol;
import '../services/server_clock.dart';
import 'gallery_item_model.dart';
import 'product_option_ref_model.dart';

class ProductModel {
  final String id;
  final String name;
  final String description;
  /// السعر المخزَّن (العادي) كما في Firestore — لا يتغير بالعرض الخاص.
  final double _price;
  final String category;
  final List<String> images;
  final int stock;
  final String sellerId;
  final String sellerName;
  final String sellerLogo;        // شعار المتجر
  final String storeDescription;  // وصف المتجر
  final double rating;
  final int reviewCount;
  final int displayWeight;
  final String currencyCode;
  final String currencySymbol;
  final DateTime createdAt;
  // ✅ جديد — اختياريان بالكامل (null افتراضياً)، لا يكسران أي منتج قديم:
  // originalPrice: السعر قبل الخصم (لعرض شارة الخصم في بطاقة المنتج).
  // dealEndsAt: نهاية عرض "صفقة اليوم" (لعرض عدّاد تنازلي في قسم العروض).
  final double? _originalPrice;
  final DateTime? dealEndsAt;

  // ═══════════════════════════════════════════════════════════════════
  //  ✅ العرض الخاص (Special Offer) — يمدّد نظام dealEndsAt القائم ولا يوازيه.
  //  offerPercent  : 1..90 نسبة الخصم من السعر العادي (null/0 = لا عرض سعري).
  //  offerStartsAt : بداية اختيارية (null = بدأ فوراً).
  //  dealEndsAt    : نهاية العرض (الحقل القديم نفسه).
  //  السعر المخزَّن يبقى العادي دائماً؛ سعر العرض يُحسب هنا عند القراءة بساعة
  //  الخادم ([ServerClock])، فينتهي العرض تلقائياً دون أي مهمة خلفية. والخادم
  //  يطبّق نفس القاعدة بالضبط عند إنشاء الطلب (offer.js)، فالعميل للعرض فقط.
  //  منتج قديم فيه dealEndsAt بلا offerPercent يبقى بدلالته القديمة (لا يتغير سعره).
  // ═══════════════════════════════════════════════════════════════════
  final int offerPercent;
  final DateTime? offerStartsAt;
  /// رسوم شحن هذا المنتج (بعملة المنتج). null = لم يحدّدها البائع (منتج قديم)
  /// فيُطبَّق الرسم الافتراضي للعملة من إعدادات الطلبات. 0 = شحن مجاني.
  final double? shippingFee;
  // ✅ جديد — مطابقة تصميم Stepper المعتمد (نسخة طبق الأصل من التصميم
  // المرجعي المعتمد من عبدالقدوس): حقلان إضافيان اختياريان بقيمة افتراضية
  // آمنة — أي منتج قديم بلا هذين الحقلين يُقرأ بلا أي مشكلة.
  final String shortDescription; // وصف مختصر (سطر واحد) — منفصل عن description التفصيلي
  final String condition;        // 'new' | 'used'
  // ✅ جديد — "+ إضافة فئة فرعية أخرى": اسم فئة فرعية مقترَحة من البائع لا
  // تنتمي لأي CategoryNode حقيقي بعد (نصّي بحت، للعرض فقط ولاطلاع الإدارة
  // — لا يُنشئ فئة حقيقية ولا يُغيّر categoryId/category الفعليين).
  final String customSubcategory;

  // ═══════════════════════════════════════════════════════════════════
  //  ✅ Universal Product Engine — حقول جديدة، كلها اختيارية بقيم
  //  افتراضية آمنة. أي منتج قديم في Firestore لا يملك هذه الحقول يُقرأ
  //  ويعمل بلا أي تغيير في السلوك (categoryId فارغ يعني استخدام category
  //  المسطّح القديم كما هو، hasVariants=false يعني منتج بسيط تقليدي).
  // ═══════════════════════════════════════════════════════════════════

  /// معرّف الفئة الجديد (شجرة هرمية). فارغ = لم يُهاجَر بعد، استخدم
  /// [category] المسطّح القديم كـ fallback (نفس السلوك الحالي تماماً).
  final String categoryId;

  /// خصائص وصفية فقط (isVariant=false) — مثال: {'ram': '8GB', 'battery': '5000mAh'}.
  /// {} افتراضياً = لا يظهر قسم Specifications إطلاقاً (Conditional Rendering).
  final Map<String, String> attributes;

  /// خصائص وصفية أخفاها البائع عن المشتري (يراها هو فقط عند التعديل).
  /// منفصلة عن [attributes] فلا تظهر في قسم المواصفات ولا في أي بحث/عرض عام.
  final Map<String, String> hiddenAttributes;

  /// محرك المعرض الكامل (فيديو + صور بأدوارها). [] افتراضياً يعني: استخدم
  /// [images] القديمة كصور Hero/Item عادية (يُبنى تلقائياً عبر [effectiveGallery]).
  final List<GalleryItemModel> gallery;

  /// لكل خاصية "متغيّر" (مثال 'color')، قائمة القيم الفعلية المعروضة لهذا
  /// المنتج تحديداً مع فهرس أول صورة لها في gallery. {} افتراضياً = بلا متغيرات.
  final Map<String, List<ProductOptionValueRef>> optionSets;

  /// هل لهذا المنتج تركيبات SKU حقيقية (subcollection variants)؟
  final bool hasVariants;

  /// أسماء الخصائص المستخدمة كمتغيرات لهذا المنتج، بالترتيب (مثال: ['color','size']).
  final List<String> variantKeys;

  /// ✅ تمثّل صور[images] القديمة كعناصر Gallery (role=hero لأول صورة،
  /// item للباقي) عندما لا يوجد [gallery] فعلي بعد — يضمن عمل شاشة تفاصيل
  /// المنتج الجديدة مع كل منتج قديم دون أي ترحيل بيانات يدوي.
  List<GalleryItemModel> get effectiveGallery {
    if (gallery.isNotEmpty) return gallery;
    if (images.isEmpty) return const [];
    return [
      GalleryItemModel(url: images.first, role: GalleryItemRole.hero),
      for (final img in images.skip(1))
        GalleryItemModel(url: img, role: GalleryItemRole.item),
    ];
  }

  /// معرّف الفئة الفعلي المستخدَم للفلترة/العرض — يفضّل الجديد الهرمي إن
  /// وُجد، وإلا يسقط تلقائياً (Fallback) لحقل category المسطّح القديم.
  String get effectiveCategoryId => categoryId.isNotEmpty ? categoryId : category;

  static const int kMinOfferPercent = 1;
  static const int kMaxOfferPercent = 90;

  /// هل العرض الخاص (بنسبة) فعّال الآن؟ (بساعة الخادم)
  bool get isOfferLive {
    if (offerPercent < kMinOfferPercent || offerPercent > kMaxOfferPercent) return false;
    final end = dealEndsAt;
    if (end == null) return false;
    final now = ServerClock.now();
    if (!now.isBefore(end)) return false;
    final st = offerStartsAt;
    if (st != null && now.isBefore(st)) return false;
    return true;
  }

  /// عرض مجدول لم يبدأ بعد (للبائع: «يبدأ لاحقاً»).
  bool get isOfferScheduled {
    final st = offerStartsAt;
    return offerPercent >= kMinOfferPercent && dealEndsAt != null && st != null &&
        ServerClock.now().isBefore(st) && ServerClock.now().isBefore(dealEndsAt!);
  }

  /// تقريب موحّد مع الخادم (offer.js): YER* أعداد صحيحة، وغيره خانتان.
  double roundMoney(double v) => currencyCode.toUpperCase().startsWith('YER')
      ? v.roundToDouble()
      : (v * 100).roundToDouble() / 100;

  /// يطبّق العرض الفعّال على سعر عادي (سعر المنتج أو تركيبته).
  double offerPriceFor(double regular) {
    if (!isOfferLive) return regular;
    final v = roundMoney(regular * (1 - offerPercent / 100));
    return v > 0 && v < regular ? v : regular;
  }

  /// السعر العادي المخزَّن.
  double get regularPrice => _price;

  /// السعر الحالي الفعلي (يشمل العرض الفعّال).
  double get price => offerPriceFor(_price);

  /// السعر المشطوب: السعر العادي أثناء العرض الفعّال، وإلا originalPrice القديم.
  double? get originalPrice => isOfferLive && price < _price ? _price : _originalPrice;

  /// قيمة originalPrice المخزَّنة (للحفظ/التعديل فقط).
  double? get storedOriginalPrice => _originalPrice;

  /// خصم «كلاسيكي» ثابت: سعر قبل الخصم مخزَّن أعلى من السعر العادي (بلا عدّاد ولا نسبة).
  /// هذا ما يظهر في «عروض اليوم». أما «العرض الخاص» فله قسمه ([isOfferLive]).
  bool get hasClassicDiscount => _originalPrice != null && _originalPrice! > _price;

  bool get hasDiscount => originalPrice != null && originalPrice! > price;
  int get discountPercent =>
      hasDiscount ? (((originalPrice! - price) / originalPrice!) * 100).round() : 0;
  bool get isActiveDeal =>
      hasDiscount && dealEndsAt != null && ServerClock.now().isBefore(dealEndsAt!);

  ProductModel({
    required this.id,
    required this.name,
    required this.description,
    required double price,
    required this.category,
    required this.images,
    required this.stock,
    required this.sellerId,
    required this.sellerName,
    this.sellerLogo        = '',
    this.storeDescription  = '',
    this.rating = 0.0,
    this.reviewCount = 0,
    this.displayWeight   = 5,
    this.currencyCode   = "SAR",
    this.currencySymbol = "RS",
    required this.createdAt,
    double? originalPrice,
    this.dealEndsAt,
    this.offerPercent = 0,
    this.offerStartsAt,
    this.shippingFee,
    this.shortDescription = '',
    this.condition = 'new',
    this.customSubcategory = '',
    this.categoryId = '',
    this.attributes = const {},
    this.hiddenAttributes = const {},
    this.gallery = const [],
    this.optionSets = const {},
    this.hasVariants = false,
    this.variantKeys = const [],
  })  : _price = price,
        _originalPrice = originalPrice;

  String get firstImage => images.isNotEmpty ? images[0] : '';

  factory ProductModel.fromMap(Map<String, dynamic> map, String id) {
    DateTime createdAt;
    final raw = map['createdAt'];
    if (raw is Timestamp) {
      createdAt = raw.toDate();
    } else if (raw is DateTime) {
      createdAt = raw;
    } else {
      createdAt = DateTime.now();
    }

    return ProductModel(
      id: id,
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      price: (map['price'] ?? 0).toDouble(),
      category: map['category'] ?? '',
      images: List<String>.from(map['images'] ?? []),
      stock: map['stock'] ?? 0,
      sellerId: map['sellerId'] ?? '',
      sellerName: map['sellerName'] ?? '',
      sellerLogo: (map['sellerLogo'] ?? '').toString(),
      storeDescription: (map['storeDescription'] ?? '').toString(),
      rating: (map['rating'] ?? 0).toDouble(),
      reviewCount: map['reviewCount'] ?? 0,
      displayWeight:   (map['displayWeight'] as num?)?.toInt() ?? 5,
      currencyCode:   (map['currencyCode']   ?? 'SAR').toString(),
      currencySymbol: normalizeCurrencySymbol(
          (map['currencyCode'] ?? 'SAR').toString(), (map['currencySymbol'] ?? 'RS').toString()),
      createdAt: createdAt,
      originalPrice: map['originalPrice'] != null ? (map['originalPrice'] as num).toDouble() : null,
      shippingFee: (map['shippingFee'] is num && (map['shippingFee'] as num) >= 0) ? (map['shippingFee'] as num).toDouble() : null,
      dealEndsAt: map['dealEndsAt'] is Timestamp ? (map['dealEndsAt'] as Timestamp).toDate() : null,
      offerPercent: (map['offerPercent'] is num) ? (map['offerPercent'] as num).round() : 0,
      offerStartsAt: map['offerStartsAt'] is Timestamp ? (map['offerStartsAt'] as Timestamp).toDate() : null,
      shortDescription: (map['shortDescription'] ?? '').toString(),
      condition: (map['condition'] ?? 'new').toString(),
      customSubcategory: (map['customSubcategory'] ?? '').toString(),
      categoryId: (map['categoryId'] ?? '').toString(),
      attributes: Map<String, String>.from(
        (map['attributes'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? const {},
      ),
      hiddenAttributes: Map<String, String>.from(
        (map['hiddenAttributes'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? const {},
      ),
      gallery: (map['gallery'] as List<dynamic>? ?? const [])
          .map((e) => GalleryItemModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      optionSets: (map['optionSets'] as Map<String, dynamic>? ?? const {}).map(
        (key, value) => MapEntry(
          key,
          (value as List<dynamic>? ?? const [])
              .map((e) => ProductOptionValueRef.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
      ),
      hasVariants: map['hasVariants'] == true,
      variantKeys: List<String>.from(map['variantKeys'] ?? const []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'price': _price,
      'category': category,
      'images': images,
      'stock': stock,
      'sellerId': sellerId,
      'sellerName': sellerName,
      // ✅ إصلاح باغ: كانا يُقرآن في fromMap لكن لم يُكتبا هنا إطلاقاً —
      // أي حفظ عبر ProductRepository (بدل الكتابة اليدوية القديمة في
      // add_product_screen.dart) كان سيُفقِد شعار المتجر ووصفه بصمت.
      if (sellerLogo.isNotEmpty) 'sellerLogo': sellerLogo,
      if (storeDescription.isNotEmpty) 'storeDescription': storeDescription,
      'rating': rating,
      'reviewCount': reviewCount,
      'displayWeight':  displayWeight,
      'currencyCode':   currencyCode,
      'currencySymbol': currencySymbol,
      'createdAt': createdAt,
      if (_originalPrice != null) 'originalPrice': _originalPrice,
      if (dealEndsAt != null) 'dealEndsAt': dealEndsAt,
      if (offerPercent > 0) 'offerPercent': offerPercent,
      if (offerStartsAt != null) 'offerStartsAt': offerStartsAt,
      if (shippingFee != null) 'shippingFee': shippingFee,
      if (shortDescription.isNotEmpty) 'shortDescription': shortDescription,
      'condition': condition,
      if (customSubcategory.isNotEmpty) 'customSubcategory': customSubcategory,
      if (categoryId.isNotEmpty) 'categoryId': categoryId,
      'attributes': attributes, // دائماً: حتى يُمسح ما أُخفي/حُذف عند التعديل
      // يُكتب دائماً (حتى فارغاً) كي يُمسح عند إظهار خاصية كانت مخفية.
      'hiddenAttributes': hiddenAttributes,
      if (gallery.isNotEmpty) 'gallery': gallery.map((e) => e.toMap()).toList(),
      if (optionSets.isNotEmpty)
        'optionSets': optionSets.map(
          (key, values) => MapEntry(key, values.map((e) => e.toMap()).toList()),
        ),
      'hasVariants': hasVariants,
      if (variantKeys.isNotEmpty) 'variantKeys': variantKeys,
    };
  }

  ProductModel copyWith({
    String? name, String? description, double? price,
    String? category, List<String>? images, int? stock,
    double? rating, int? reviewCount, int? displayWeight,
  }) {
    return ProductModel(
      id: id, sellerId: sellerId, sellerName: sellerName, createdAt: createdAt,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? _price,
      category: category ?? this.category,
      images: images ?? this.images,
      stock: stock ?? this.stock,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      displayWeight: displayWeight ?? this.displayWeight,
    );
  }
}
