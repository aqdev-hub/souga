// lib/utils/onboarding_assets.dart
//
// ✅ تحميل صور الترحيب بذكاء ومتسامح مع التسمية:
//   - يقرأ AssetManifest الفعلي ويختار الصورة المناسبة لكل شريحة وللثيم الحالي (فاتح/داكن).
//   - يقبل أي امتداد (webp/png/jpg/PNG) وأي اسم يحوي one/two/three/four أو 1..4،
//     والوسم dark/light في الاسم (مثل onboarding_one_dark.webp).
//   - الأولوية للثيم الداكن: وسم dark ثم بدون وسم ثم light. وللفاتح: light ثم بدون وسم ثم dark.
//   - لو لم يُعثر على شيء يرجع null (والواجهة ترسم أيقونة بديلة جميلة بدل أيقونة الخطأ).
import 'package:flutter/services.dart';

class OnboardingAssets {
  static const _words = <List<String>>[
    ['one', 'first', '1'],
    ['two', 'second', '2'],
    ['three', 'third', '3'],
    ['four', 'fourth', '4'],
  ];
  static const _imgExt = ['.webp', '.png', '.jpg', '.jpeg'];

  static List<String>? _keys;
  static Future<List<String>> _load() async {
    if (_keys != null) return _keys!;
    try {
      final m = await AssetManifest.loadFromAssetBundle(rootBundle);
      _keys = m.listAssets().where((k) {
        final l = k.toLowerCase();
        return l.contains('onboarding') && _imgExt.any(l.endsWith);
      }).toList();
    } catch (_) {
      _keys = <String>[];
    }
    return _keys!;
  }

  static String _base(String key) {
    var n = key.split('/').last.toLowerCase();
    final dot = n.lastIndexOf('.');
    if (dot > 0) n = n.substring(0, dot);
    return n;
  }

  static bool _matchesIndex(String base, int i) {
    final n = base.replaceAll('onboarding', '').replaceAll('dark', '').replaceAll('light', '');
    return _words[i].any((w) {
      if (w.length == 1) return RegExp('(?<!\\d)$w(?!\\d)').hasMatch(n);
      return n.contains(w);
    });
  }

  /// مسار الصورة المناسبة للشريحة [i] والثيم، أو null.
  static Future<String?> resolve(int i, {required bool dark}) async {
    final keys = await _load();
    String? best;
    var bestScore = -1;
    for (final k in keys) {
      final b = _base(k);
      if (!_matchesIndex(b, i)) continue;
      final isDark = b.contains('dark');
      final isLight = b.contains('light');
      final inFolder = k.toLowerCase().contains('/onboarding/');
      int s;
      if (dark) {
        s = isDark ? 30 : (!isLight ? 20 : 10);
      } else {
        s = isLight ? 30 : (!isDark ? 20 : 10);
      }
      if (inFolder) s += 5;
      if (k.toLowerCase().endsWith('.webp')) s += 1; // الأحدث/الأخف
      if (s > bestScore) { bestScore = s; best = k; }
    }
    return best;
  }
}
