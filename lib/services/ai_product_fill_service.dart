// lib/services/ai_product_fill_service.dart
//
// ✅ تعبئة نموذج «إضافة منتج» بالذكاء الاصطناعي من الصور + شرح البائع (POST /ai-fill-product).
// الصور تُرفع أولاً إلى ImageKit (نفس مسار رفع الصور في النموذج)، ثم تُرسل روابطها فقط للسيرفر
// الذي يحلّلها بـ Gemini ويعيد «مسودة» منظَّفة. لا يُنشر شيء تلقائياً: المسودة تُطبَّق على
// حقول النموذج ويراجعها البائع ويعدّلها قبل النشر. أي فشل يُعاد كرسالة عربية دون كسر الشاشة.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_client.dart';

class AiFillImage {
  final int index;            // فهرس الصورة في القائمة المرسلة
  final String role;          // main | side | option
  final String? attribute;    // لـ option: اسم الخاصية
  final String? value;        // لـ option: قيمة الخيار
  const AiFillImage({required this.index, required this.role, this.attribute, this.value});

  factory AiFillImage.fromMap(Map<String, dynamic> m) => AiFillImage(
        index: (m['index'] as num?)?.toInt() ?? -1,
        role: (m['role'] ?? 'side').toString(),
        attribute: m['attribute']?.toString(),
        value: m['value']?.toString(),
      );
}

class AiFillValue {
  final String label;
  final String? hex;
  const AiFillValue(this.label, [this.hex]);
}

/// سعر/كمية تركيبة محددة (عند اختلافها بين الخيارات)
class AiVariantPrice {
  final Map<String, String> combo; // اسم الخاصية → قيمة الخيار
  final double price;
  final double? originalPrice;
  final int? quantity;
  const AiVariantPrice({required this.combo, required this.price, this.originalPrice, this.quantity});
}

class AiFillAttribute {
  final String name;
  final String kind; // spec | options | measure | color
  final List<AiFillValue> values;
  const AiFillAttribute({required this.name, required this.kind, required this.values});
}

class AiProductDraft {
  final String name;
  final String shortDescription;
  final String longDescription;
  final String? categoryId;
  final String? rootCategoryId;   // عند اقتراح فئة فرعية جديدة
  final String? newSubcategory;
  final String? pricingMode;      // unified | perOption | null
  final List<AiVariantPrice> variantPrices;
  final String? condition;
  final double? price;
  final double? originalPrice;
  final String? currency;
  /// السعر بريال يمني لكن لم يتضح (من الشرح/الصور) أهو قديم أم جديد → يختاره البائع يدوياً.
  final bool yemeniAmbiguous;
  /// لم يُذكر في شرح البائع ما يحدّد عملة السعر (فلا تُخمَّن) → يختارها البائع.
  final bool currencyUnclear;
  final int? quantity;
  final List<AiFillImage> images;
  final List<AiFillAttribute> attributes;

  const AiProductDraft({
    required this.name,
    required this.shortDescription,
    required this.longDescription,
    this.categoryId,
    this.rootCategoryId,
    this.newSubcategory,
    this.pricingMode,
    this.variantPrices = const [],
    this.condition,
    this.price,
    this.originalPrice,
    this.currency,
    this.yemeniAmbiguous = false,
    this.currencyUnclear = false,
    this.quantity,
    this.images = const [],
    this.attributes = const [],
  });

  factory AiProductDraft.fromMap(Map<String, dynamic> m) {
    double? d(dynamic v) => v is num ? v.toDouble() : null;
    return AiProductDraft(
      name: (m['name'] ?? '').toString(),
      shortDescription: (m['shortDescription'] ?? '').toString(),
      longDescription: (m['longDescription'] ?? '').toString(),
      categoryId: m['categoryId']?.toString(),
      rootCategoryId: m['rootCategoryId']?.toString(),
      newSubcategory: m['newSubcategory']?.toString(),
      pricingMode: m['pricingMode']?.toString(),
      variantPrices: [
        for (final v in (m['variantPrices'] as List? ?? const []))
          if (v is Map && v['price'] is num)
            AiVariantPrice(
              combo: {
                for (final c in (v['combo'] as List? ?? const []))
                  if (c is Map) (c['attribute'] ?? '').toString(): (c['value'] ?? '').toString(),
              },
              price: (v['price'] as num).toDouble(),
              originalPrice: v['originalPrice'] is num ? (v['originalPrice'] as num).toDouble() : null,
              quantity: (v['quantity'] as num?)?.toInt(),
            ),
      ],
      condition: m['condition']?.toString(),
      price: d(m['price']),
      originalPrice: d(m['originalPrice']),
      currency: m['currency']?.toString(),
      yemeniAmbiguous: m['yemeniAmbiguous'] == true,
      currencyUnclear: m['currencyUnclear'] == true,
      quantity: (m['quantity'] as num?)?.toInt(),
      images: [
        for (final i in (m['images'] as List? ?? const []))
          if (i is Map) AiFillImage.fromMap(Map<String, dynamic>.from(i)),
      ],
      attributes: [
        for (final a in (m['attributes'] as List? ?? const []))
          if (a is Map)
            AiFillAttribute(
              name: (a['name'] ?? '').toString(),
              kind: (a['kind'] ?? 'spec').toString(),
              values: [
                for (final v in (a['values'] as List? ?? const []))
                  if (v is Map) AiFillValue((v['label'] ?? '').toString(), v['hex']?.toString()),
              ],
            ),
      ],
    );
  }
}

class AiFillResult {
  final AiProductDraft? draft;
  final String? error;
  const AiFillResult._(this.draft, this.error);
  factory AiFillResult.success(AiProductDraft d) => AiFillResult._(d, null);
  factory AiFillResult.failure(String e) => AiFillResult._(null, e);
}

class AiProductFillService {
  static const String _serverUrl = ApiClient.serverBaseUrl;

  /// [categories]: قائمة الفئات الورقية [{id, path}]؛ [currencies]: رموز العملات المسموحة.
  static Future<AiFillResult> fill({
    required List<String> imageUrls,
    required String hint,
    required List<Map<String, String>> categories,
    List<Map<String, String>> roots = const [],
    required List<String> currencies,
  }) async {
    if (imageUrls.isEmpty) return AiFillResult.failure('أضف صورة واحدة على الأقل.');
    try {
      final res = await http.post(
        Uri.parse('$_serverUrl/ai-fill-product'),
        headers: await ApiClient.authHeaders(),
        body: jsonEncode({
          'imageUrls': imageUrls,
          'hint': hint,
          'categories': categories,
          'roots': roots,
          'currencies': currencies,
        }),
      ).timeout(const Duration(seconds: 100)); // cold start للسيرفر + تحليل الصور
      if (res.statusCode == 401 || res.statusCode == 403 || res.statusCode == 429) {
        return AiFillResult.failure(ApiClient.friendlyAuthError(res.statusCode));
      }
      if (res.statusCode != 200) {
        var msg = 'تعذّر تحليل المنتج الآن. حاول لاحقاً أو أدخل البيانات يدوياً.';
        try {
          final m = (jsonDecode(res.body) as Map<String, dynamic>)['message'];
          if (m is String && m.isNotEmpty) msg = m;
        } catch (_) {}
        return AiFillResult.failure(msg);
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final draft = body['draft'];
      if (draft is! Map) return AiFillResult.failure('لم تصل نتيجة صالحة. حاول مجدداً.');
      return AiFillResult.success(AiProductDraft.fromMap(Map<String, dynamic>.from(draft)));
    } catch (e) {
      debugPrint('[AiProductFill] error: $e');
      return AiFillResult.failure('تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مجدداً.');
    }
  }
}
