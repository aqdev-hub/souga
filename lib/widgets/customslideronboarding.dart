// lib/widgets/customslideronboarding.dart
//
// ✅ نفس اسم الكلاس تماماً (CustomSliderOnBoarding) — نُقل لمجلد lib/widgets/.
//
// ✅ تحسينات:
//   - الألوان الثابتة استُبدلت بـ context.colors (توافق كامل مع الوضع الداكن).
//   - المسافات الثابتة (SizedBox height:80 مرتين) استُبدلت بمسافات مرنة
//     (Expanded/Spacer) لتفادي أي فيضان (overflow) على الشاشات الصغيرة.
//   - إزالة علامات `!` لأن حقول OnBoardingModel أصبحت required (غير قابلة للـ null).
//   - الصورة الآن داخل Expanded مع BoxFit.contain لتظهر كاملة ومتناسقة الحجم
//     مهما اختلفت أبعاد كل صورة من الصور الأربع.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/onboarding_controller.dart';
import '../utils/app_colors.dart';
import '../utils/onboarding_assets.dart';
import '../utils/static.dart';

class CustomSliderOnBoarding extends StatelessWidget {
  const CustomSliderOnBoarding({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = context.read<OnBoardingControllerImp>();
    final colors = context.colors;

    return PageView.builder(
      controller: controller.pageController,
      itemCount: onBoardingList.length,
      onPageChanged: controller.onPageChanged,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            const SizedBox(height: 16),
            Text(onBoardingList[i].title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                    color: colors.textPrimary)),
            const SizedBox(height: 16),
            Expanded(child: _OnboardingImage(index: i)),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              alignment: Alignment.center,
              child: Text(
                onBoardingList[i].body,
                textAlign: TextAlign.center,
                style: TextStyle(
                    height: 1.6,
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صورة الشريحة: تتبع الثيم الفعّال (فاتح/داكن) وتتسامح مع تسمية/امتداد الملفات.
class _OnboardingImage extends StatefulWidget {
  final int index;
  const _OnboardingImage({required this.index});
  @override
  State<_OnboardingImage> createState() => _OnboardingImageState();
}

class _OnboardingImageState extends State<_OnboardingImage> {
  Future<String?>? _future;
  bool? _dark;

  static const _fallbackIcons = [
    Icons.storefront_rounded, Icons.payments_rounded, Icons.map_rounded, Icons.local_shipping_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (_dark != dark) {
      _dark = dark;
      _future = OnboardingAssets.resolve(widget.index, dark: dark);
    }
    return FutureBuilder<String?>(
      future: _future,
      builder: (context, snap) {
        final path = snap.data;
        if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
        Widget fallback() => Center(
              child: Icon(_fallbackIcons[widget.index % _fallbackIcons.length],
                  size: 96, color: context.colors.primary.withValues(alpha: 0.85)),
            );
        if (path == null) return fallback();
        final img = Image.asset(path, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback());
        // لو الثيم فاتح ولم توجد نسخة فاتحة (الصورة المتاحة داكنة الخلفية): نعرضها داخل بطاقة داكنة مقصودة
        // بدل أن تبدو ملصوقة على خلفية فاتحة.
        if (!dark && !path.toLowerCase().contains('light')) {
          return Center(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFF0B0B0F), borderRadius: BorderRadius.circular(28)),
              child: img,
            ),
          );
        }
        return img;
      },
    );
  }
}
