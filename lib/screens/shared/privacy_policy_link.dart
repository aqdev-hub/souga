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
    final base = onArt ? Colors.white.withValues(alpha: 0.92) : colors.textSecondary;
    final link = onArt ? const Color(0xFFFFE3A3) : colors.primary;
    final shadow = onArt ? const [Shadow(color: Color(0x99000000), blurRadius: 4)] : null;
    return InkWell(
      onTap: () => PrivacyPolicy.open(context),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: Text.rich(
          TextSpan(style: TextStyle(fontSize: 11.5, color: base, shadows: shadow), children: [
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
