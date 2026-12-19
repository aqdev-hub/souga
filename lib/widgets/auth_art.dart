// lib/widgets/auth_art.dart
//
// زخارف شاشات الدخول/التسجيل = صور جاهزة في الأصول (assets/images/auth/) بدل الرسم البرمجي.
// الصور للزخارف فقط (حرير + شريط ذهبي + حقيبة + سلة + فوتر)؛ أما البطاقة والحقول والأزرار والنصوص
// والشعار فتبقى عناصر Flutter حقيقية (متجاوبة وتفاعلية).
//
// الإحداثيات بوحدات مرجعية: العرض 841 وحدة (يُقاس بـ w/841).
// الداكن = قرمزي + أسود، الفاتح = أزرق سماوي + أزرق نيلي (نفس التصميم بلونين متناغمين).

import 'package:flutter/widgets.dart';

const double kArtW = 841.0;
const double kHeaderArtH = 700.0;   // ارتفاع صورة الهيدر (وحدات)
const double kFooterArtH = 240.0;   // ارتفاع صورة الفوتر (وحدات)

const _dir = 'assets/images/auth';

String _p(String name, bool dark) => '$_dir/auth_${name}_${dark ? 'dark' : 'light'}.webp';

Widget _img(String path, {double? width, double? height}) => Image.asset(
      path,
      width: width,
      height: height,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );

/// خلفية الهيدر (+ الحقيبة والسلة عند !compact). [s] = عرض الشاشة / 841.
/// [compact]: بلا حقيبة/سلة ومزاحة لأعلى للشاشات الداخلية.
class AuthHeaderArt extends StatelessWidget {
  final double s;
  final bool dark;
  final bool compact;
  const AuthHeaderArt({super.key, required this.s, required this.dark, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: 0, width: kArtW * s, top: compact ? -110 * s : 0, height: kHeaderArtH * s,
            child: _img(_p('header', dark)),
          ),
          if (!compact) ...[
            // الحقيبة (يسار) والسلة (يمين) — صورتان مستقلتان بلون الثيم
            Positioned(left: 10 * s, top: 110 * s, width: 260 * s, height: 300 * s, child: _img(_p('bag', dark))),
            Positioned(left: 665 * s, top: 283 * s, width: 160 * s, height: 160 * s, child: _img(_p('cart', dark))),
          ],
        ]),
      ),
    );
  }
}

/// الزخرفة السفلية: ملتصقة بأسفل الشاشة وتمتد خلف شريط التنقل (edge-to-edge).
class AuthFooterArt extends StatelessWidget {
  final double s;
  final bool dark;
  const AuthFooterArt({super.key, required this.s, required this.dark});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(children: [
        const Spacer(),
        _img(_p('footer', dark), width: kArtW * s, height: kFooterArtH * s),
      ]),
    );
  }
}

/// الخط الذهبي اللامع تحت العبارة التعريفية (هلال سميك مدبّب الطرفين).
class AuthGoldUnderline extends StatelessWidget {
  final double width;
  final bool dark;
  const AuthGoldUnderline({super.key, required this.width, required this.dark});
  @override
  Widget build(BuildContext context) =>
      _img(_p('underline', dark), width: width, height: width * 34 / 260);
}

/// شعار سوجا بخلفية شفافة (حلقة ذهبية + حروف) — يناسب الثيمين لأن ما خلفه هو الهيدر نفسه.
class AuthLogo extends StatelessWidget {
  final double size;
  const AuthLogo({super.key, required this.size});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // توهّج ذهبي ناعم خلف الحلقة
            boxShadow: [BoxShadow(color: const Color(0x66E9B964), blurRadius: size * 0.12, spreadRadius: -size * 0.02)],
          ),
          child: Image.asset('$_dir/auth_logo.webp', fit: BoxFit.contain, filterQuality: FilterQuality.high, excludeFromSemantics: true),
        ),
      );
}
