// lib/services/hero_composite_service.dart
//
//  ✅ صورة رئيسية مركّبة: المنتج بحجمه الطبيعي بلون واحد + بطاقات دائرية
//  صغيرة أسفلها لكل لون آخر (توحي للمشتري بتعدد الألوان من أول نظرة).
//
//  قرار تصميمي: التركيب حتمي (dart:ui) من صور البائع نفسه — لا يُولِّد
//  الذكاء الاصطناعي صورة جديدة، حتى لا يتغيّر شكل المنتج أو لونه الحقيقي
//  (صورة مُولَّدة مضلِّلة للمشتري وقد تخالف سياسات المتاجر). الصور الأصلية
//  لا تُمسّ ولا تُحذف؛ تبقى صور الألوان كما هي.

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'imagekit_service.dart';

class HeroCompositeService {
  HeroCompositeService._();

  static const int _size = 1080;
  /// حتى 5 بطاقات في صف واحد (كما كان)، وحتى 10 في صفّين بنفس القطر — لا تُصغَّر الدوائر
  /// ولا يُشوَّه المنتج (يُرسم contain في مرحلة أقصر).
  static const int maxCards = 10;
  static const int _perRow = 5;

  static Future<ui.Image?> _load(String url) async {
    try {
      final res = await http
          .get(Uri.parse(ImageKitService.productHiResUrl(url)))
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      final codec = await ui.instantiateImageCodec(res.bodyBytes);
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  /// يرسم [img] داخل [dst]: contain (كامل الصورة) أو cover (ملء مع قص مركزي).
  static void _paint(ui.Canvas c, ui.Image img, ui.Rect dst, {required bool cover}) {
    final sw = img.width.toDouble();
    final sh = img.height.toDouble();
    final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;
    if (cover) {
      final scale = math.max(dst.width / sw, dst.height / sh);
      final cw = dst.width / scale;
      final ch = dst.height / scale;
      final src = ui.Rect.fromLTWH((sw - cw) / 2, (sh - ch) / 2, cw, ch);
      c.drawImageRect(img, src, dst, paint);
    } else {
      final scale = math.min(dst.width / sw, dst.height / sh);
      final w = sw * scale;
      final h = sh * scale;
      final out = ui.Rect.fromLTWH(dst.left + (dst.width - w) / 2, dst.top + (dst.height - h) / 2, w, h);
      c.drawImageRect(img, ui.Rect.fromLTWH(0, 0, sw, sh), out, paint);
    }
  }

  /// خلفية: الصورة بوضع cover مع تمويه (تملأ الإطار كله بألوان الصورة نفسها).
  static void _paintBlurCover(ui.Canvas c, ui.Image img, ui.Rect dst) {
    final sw = img.width.toDouble(), sh = img.height.toDouble();
    final scale = math.max(dst.width / sw, dst.height / sh) * 1.08; // هامش لتفادي حواف التمويه
    final w = sw * scale, h = sh * scale;
    final out = ui.Rect.fromLTWH(dst.left + (dst.width - w) / 2, dst.top + (dst.height - h) / 2, w, h);
    c.drawImageRect(img, ui.Rect.fromLTWH(0, 0, sw, sh), out,
        ui.Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 36, sigmaY: 36, tileMode: ui.TileMode.clamp));
  }

  /// يُنشئ ملف PNG مركّباً. [mainUrl] الصورة الكبيرة، و[otherUrls] تُرسم
  /// كبطاقات دائرية (حتى [maxCards]، صفّان عند تجاوز 5). يُعيد null عند تعذّر تنزيل الرئيسية.
  static Future<File?> compose({required String mainUrl, required List<String> otherUrls}) async {
    final main = await _load(mainUrl);
    if (main == null) return null;
    final cards = <ui.Image>[];
    for (final u in otherUrls.take(maxCards)) {
      final im = await _load(u);
      if (im != null) cards.add(im);
    }
    if (cards.isEmpty) return null;

    final s = _size.toDouble();
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec, ui.Rect.fromLTWH(0, 0, s, s));
    const full = ui.Rect.fromLTWH(0, 0, 1080, 1080);

    // ① خلفية من الصورة الرئيسية نفسها (cover + تمويه خفيف + تفتيح) فيبدو المشهد كله صورة واحدة بلا أشرطة
    c.drawRect(full, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    c.save();
    c.clipRect(full);
    _paintBlurCover(c, main, full);
    c.drawRect(full, ui.Paint()..color = const ui.Color(0x38FFFFFF));
    c.restore();

    // ③-أ تخطيط البطاقات: صف واحد (n ≤ 5: كما كان تماماً) أو صفّان بنفس قطر الصف الخماسي
    final n = cards.length;
    const gap = 18.0;
    final dFull = (1000.0 - (_perRow - 1) * gap) / _perRow; // 185.6 = قطر 5 بطاقات
    final d = n <= _perRow ? math.min(206.0, (1000.0 - (n - 1) * gap) / n) : dFull;
    final topCount = n <= _perRow ? 0 : n ~/ 2;       // الصف العلوي أقل أو يساوي السفلي
    final rows = <List<ui.Image>>[
      if (topCount > 0) cards.sublist(0, topCount),
      cards.sublist(topCount),
    ];
    final bottomCy = 1080 - 40 - d / 2;
    final rowsTop = bottomCy - d / 2 - (rows.length - 1) * (d + gap);

    // ② المنتج بنسبته الطبيعية كاملاً (بلا اقتصاص ولا تشويه) فوق البطاقات؛ 890 مع صف واحد
    final stageH = rows.length == 1 ? 890.0 : (rowsTop - 24).clamp(560.0, 890.0).toDouble();
    final stage = ui.Rect.fromLTWH(0, 0, 1080, stageH);
    _paint(c, main, stage, cover: false);

    // ③ البطاقات الدائرية: معلّقة بأسفل الصورة نفسها، حلقة بيضاء سميكة + ظل ناعم
    for (var ri = 0; ri < rows.length; ri++) {
      final row = rows[ri];
      final cy = bottomCy - (rows.length - 1 - ri) * (d + gap);
      final total = row.length * d + (row.length - 1) * gap;
      var x = (s - total) / 2;
      for (final im in row) {
        final r = ui.Rect.fromLTWH(x, cy - d / 2, d, d);
        c.drawCircle(r.center.translate(0, 5), d / 2 + 2,
            ui.Paint()
              ..color = const ui.Color(0x55000000)
              ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 10));
        c.drawCircle(r.center, d / 2, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
        final inner = r.deflate(8);
        c.save();
        c.clipPath(ui.Path()..addOval(inner));
        c.drawRect(inner, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
        _paint(c, im, inner, cover: true);
        c.restore();
        c.drawCircle(
          inner.center, inner.width / 2,
          ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = const ui.Color(0x26000000),
        );
        x += d + gap;
      }
    }

    final img = await rec.endRecording().toImage(_size, _size);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return null;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/hero_composite_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    return file;
  }
}
