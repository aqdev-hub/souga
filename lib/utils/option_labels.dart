// lib/utils/option_labels.dart
//
// ✅ عرض خيارات المنتج في الطلبات/السلة بتسميات عربية مفهومة.
// المشكلة التي يحلّها: طلبات (قديمة خصوصاً) كانت تحفظ optionValues التقنية كما هي
// ({color: red, size: xl, ram: 8gb} أو معرّفات مثل custom_color_0) فتظهر للبائع/العميل
// بالإنجليزية وبأرقام. الطلبات الجديدة تُحفظ مترجَمة من السيرفر (variant_labels.js)،
// وهذه الدالة تُصلح عرض القديم + تحمي أي حالة لم تُترجَم.
// القواميس مطابقة لقواميس السيرفر (variant_labels.js) — عدّلهما معاً.

const Map<String, String> kAttrNamesAr = {
  'color': 'اللون', 'size': 'المقاس', 'ram': 'الرام', 'storage': 'التخزين', 'material': 'نوع القماش',
  'processor': 'المعالج', 'battery': 'البطارية', 'brand': 'العلامة التجارية', 'model': 'الموديل',
  'weight': 'الوزن', 'capacity': 'السعة', 'volume': 'الحجم', 'length': 'الطول', 'width': 'العرض',
  'height': 'الارتفاع', 'power': 'القدرة', 'voltage': 'الجهد', 'flavor': 'النكهة', 'scent': 'الرائحة',
  'age': 'العمر', 'gender': 'الفئة', 'type': 'النوع', 'style': 'الستايل', 'pattern': 'النقشة',
  'shoe_size': 'مقاس الحذاء', 'screen_size': 'حجم الشاشة', 'memory': 'الذاكرة', 'resolution': 'الدقة',
  'warranty': 'الضمان', 'condition': 'الحالة', 'year': 'السنة', 'season': 'الموسم', 'quantity': 'الكمية',
  'pack': 'العبوة', 'unit': 'الوحدة', 'sim': 'الشريحة', 'network': 'الشبكة',
};

const Map<String, String> kColorsAr = {
  'red': 'أحمر', 'blue': 'أزرق', 'green': 'أخضر', 'yellow': 'أصفر', 'black': 'أسود', 'white': 'أبيض',
  'gray': 'رمادي', 'grey': 'رمادي', 'silver': 'فضي', 'gold': 'ذهبي', 'pink': 'وردي', 'purple': 'بنفسجي',
  'orange': 'برتقالي', 'brown': 'بني', 'beige': 'بيج', 'navy': 'كحلي', 'maroon': 'عنابي', 'burgundy': 'عنابي',
  'turquoise': 'تركوازي', 'cyan': 'سماوي', 'teal': 'أخضر مزرق', 'khaki': 'كاكي', 'cream': 'كريمي',
  'olive': 'زيتي', 'lavender': 'لافندر', 'mint': 'نعناعي', 'coral': 'مرجاني', 'bronze': 'برونزي',
  'copper': 'نحاسي', 'rose': 'وردي', 'ivory': 'عاجي', 'multicolor': 'متعدد الألوان', 'multi': 'متعدد الألوان',
  'transparent': 'شفاف', 'clear': 'شفاف',
};

const Map<String, String> _kValuesAr = {
  'yes': 'نعم', 'no': 'لا', 'true': 'نعم', 'false': 'لا', 'new': 'جديد', 'used': 'مستعمل', 'men': 'رجالي',
  'women': 'نسائي', 'kids': 'أطفال', 'boys': 'أولادي', 'girls': 'بناتي', 'unisex': 'للجنسين',
};

const Map<String, String> _kUnitsAr = {
  'gb': 'GB', 'tb': 'TB', 'mb': 'MB', 'kg': 'كجم', 'g': 'جم', 'ml': 'مل', 'l': 'لتر', 'cm': 'سم', 'mm': 'ملم',
  'm': 'م', 'w': 'واط', 'mah': 'mAh', 'inch': 'بوصة', 'in': 'بوصة',
};

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');
final RegExp _sizeTok = RegExp(r'^(xxs|xs|s|m|l|xl|xxl|xxxl|2xl|3xl|4xl)$', caseSensitive: false);
final RegExp _unitTok = RegExp(r'^(\d+(?:\.\d+)?)\s*(gb|tb|mb|kg|g|ml|l|cm|mm|m|w|mah|inch|in)$', caseSensitive: false);
final RegExp _techPrefix = RegExp(r'^(custom|attr|opt|val|v)[_-]', caseSensitive: false);
final RegExp _hexLong = RegExp(r'^[0-9a-f]{12,}$', caseSensitive: false);
final RegExp _longDigits = RegExp(r'\d{6,}');

bool _isTechnical(String s) => _techPrefix.hasMatch(s) || _hexLong.hasMatch(s) || _longDigits.hasMatch(s);

/// اسم عربي للخاصية، أو null إن كان المفتاح معرّفاً تقنياً لا يصلح للعرض.
String? prettyAttrName(String key, {Map<String, String>? known}) {
  final k = key.trim();
  if (k.isEmpty) return null;
  if (_arabic.hasMatch(k)) return k;
  final d = known?[k];
  if (d != null && d.isNotEmpty) return d;
  final low = k.toLowerCase();
  final n = kAttrNamesAr[low];
  if (n != null) return n;
  if (_isTechnical(k)) return null;
  final clean = k.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  return clean.isEmpty ? null : clean;
}

/// قيمة عربية مفهومة، أو null إن كانت معرّفاً تقنياً.
String? prettyOptionValue(String value) {
  final v = value.trim();
  if (v.isEmpty) return null;
  if (_arabic.hasMatch(v)) return v;
  final low = v.toLowerCase();
  final c = kColorsAr[low];
  if (c != null) return c;
  final x = _kValuesAr[low];
  if (x != null) return x;
  if (_sizeTok.hasMatch(v)) return v.toUpperCase();
  final m = _unitTok.firstMatch(v);
  if (m != null) return '${m.group(1)} ${_kUnitsAr[m.group(2)!.toLowerCase()]}';
  if (_isTechnical(v)) return null;
  if (RegExp(r'^[0-9.]+$').hasMatch(v)) return v;
  final clean = v.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  return clean.isEmpty ? null : clean;
}

/// يحوّل خريطة خيارات خام/مترجَمة إلى {اسم عربي: قيمة عربية} ويتجاوز غير القابل للعرض.
Map<String, String> prettyVariantOptions(Map<String, String> raw, {Map<String, String>? knownNames}) {
  final out = <String, String>{};
  raw.forEach((k, v) {
    final val = prettyOptionValue(v);
    if (val == null) return;
    var name = prettyAttrName(k, known: knownNames) ?? 'الخيار';
    var n = name;
    var i = 2;
    while (out.containsKey(n)) {
      n = '$name ${i++}';
    }
    out[n] = val;
  });
  return out;
}
