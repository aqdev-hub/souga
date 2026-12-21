// lib/screens/shared/privacy_policy_link.dart
//
// سياسة الخصوصية صفحة واحدة في الموقع (ssg/static-base/privacy.html في السيرفر):
//   https://souga-5fdb3.web.app/privacy
// التطبيق لا يحمل نسخة منها؛ كل زر يحتاجها يفتح الرابط نفسه، فتعديل الصفحة يسري فوراً بلا تحديث للتطبيق.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/app_colors.dart';

const String kPrivacyPolicyUrl = 'https://souga-5fdb3.web.app/privacy';

class PrivacyPolicy {
  /// يفتح صفحة السياسة في المتصفح؛ وإن تعذّر يُظهر رسالة بالرابط.
  static Future<void> open(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(kPrivacyPolicyUrl), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      messenger?.showSnackBar(const SnackBar(
        content: Text('تعذّر فتح الصفحة. افتح الرابط: $kPrivacyPolicyUrl'),
      ));
    }
  }
}

/// سطر موافقة صغير (سطر واحد) يفتح السياسة عند الضغط.
/// [onArt] = فوق زخرفة التذييل الداكنة (نص أبيض) كما في أسفل شاشة الدخول.
class PrivacyConsentNote extends StatelessWidget {
  final bool onArt;
  const PrivacyConsentNote({super.key, this.onArt = false});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // ألوان تتبع الثيم: داكن → نص أبيض ورابط ذهبي فاتح، فاتح → كحلي ورابط أزرق غامق
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = onArt
        ? (dark ? const Color(0xFFF4F4F8) : const Color(0xFF0A2540))
        : colors.textSecondary;
    final link = onArt
        ? (dark ? const Color(0xFFFFD98A) : const Color(0xFF07518A))
        : colors.primary;
    final shadow = onArt && dark ? const [Shadow(color: Color(0x99000000), blurRadius: 4)] : null;
    return InkWell(
      onTap: () => PrivacyPolicy.open(context),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: Text.rich(
          TextSpan(style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: base, shadows: shadow), children: [
            const TextSpan(text: 'بمتابعتك فإنك توافق على '),
            TextSpan(
              text: 'سياسة الخصوصية',
              style: TextStyle(color: link, fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
            ),
          ]),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
