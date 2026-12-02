// ⚠️ ملف مُولَّد من tools/gen_privacy.py — لا تعدّله يدوياً؛ عدّل المصدر وأعد التوليد
// (يُولَّد معه ssg/static-base/privacy.html في السيرفر ليبقى النصان متطابقين).
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../utils/app_colors.dart';

const String kPrivacyPolicyUrl = 'https://souga-5fdb3.web.app/privacy';
const String _kUpdated = '2 ديسمبر 2026';
const String _kEmail = 'sba849198@gmail.com';
const String _kWhatsapp = 'https://wa.me/967778942829';

class _PolicySection {
  final String title;
  final List<String> bullets;
  const _PolicySection(this.title, this.bullets);
}

const String _kIntro = 'سوجا (Souga) سوق إلكتروني عربي يربط البائعين بالمشترين. نوضّح في هذه الصفحة بشفافية ما نجمعه من بيانات، ولماذا، ومع من تُعالَج، وما هي خياراتك. باستخدامك التطبيق أو إنشاء حساب فيه فإنك تقرّ بقراءة هذه السياسة.';

const List<_PolicySection> _kSections = [
  _PolicySection('١. البيانات التي نجمعها', [
    'بيانات الحساب: الاسم، البريد الإلكتروني، كلمة المرور (تُدار عبر Firebase Authentication ولا نراها)، ورقم الهاتف إن أدخلته. عند الدخول بحساب Google نستلم الاسم والبريد وصورة الحساب.',
    'بيانات التوصيل والطلبات: العنوان وملاحظاته والموقع الجغرافي (إحداثيات) عند منحك إذن الموقع لتحديد مكان التوصيل، ومحتوى الطلبات وحالتها وطريقة الدفع المختارة.',
    'محتوى تنشئه أنت: صور ومنتجات البائع وأوصافها وأسعارها، التقييمات، والمحادثات بين المشتري والبائع.',
    'بيانات تقنية: رمز الإشعارات (FCM) لإرسال تنبيهات الطلبات، ونوع الجهاز وإصدار التطبيق لأغراض الدعم والتحديث.'
  ]),
  _PolicySection('٢. كيف نستخدم بياناتك', [
    'تشغيل الخدمة: إنشاء الحساب وإتمام الطلبات وتوصيلها وعرض المنتجات والتواصل بين الأطراف.',
    'إرسال رسائل التحقق (رمز البريد) وإشعارات الطلبات والرسائل.',
    'تحسين التطبيق ومنع الاحتيال وإساءة الاستخدام وتقديم الدعم.',
    'لا نبيع بياناتك الشخصية ولا نؤجّرها لأي جهة، ولا نعرض إعلانات مستهدفة.'
  ]),
  _PolicySection('٣. مع من نشارك البيانات', [
    'البائع: عند إتمام طلب يصل إلى البائع اسمك ورقم هاتفك وعنوان التوصيل (وموقعك إن حدّدته) بالقدر اللازم لتجهيز الطلب وتوصيله.',
    'مزوّدو الخدمة الذين يعالجون البيانات نيابةً عنا: Google Firebase (المصادقة وقاعدة البيانات والإشعارات)، ImageKit (استضافة الصور)، Render (تشغيل خادم التطبيق)، وخدمات إرسال البريد (Brevo / Resend / Gmail) لرسائل التحقق.',
    'خدمات الذكاء الاصطناعي: عند استخدام ميزات مثل المساعد الذكي أو كتابة وصف المنتج أو الإعلان يُرسَل نص المنتج وصوره (أو سؤالك) إلى Google Gemini لمعالجته وإرجاع النتيجة فقط.',
    'الجهات القانونية: قد نفصح عن بيانات إذا طُلب ذلك بموجب القانون أو لحماية حقوق المستخدمين وسلامتهم.'
  ]),
  _PolicySection('٤. الأذونات التي يطلبها التطبيق', [
    'الموقع: نطلب إذن الموقع عند إتمام الطلب لتحديد موقع التوصيل بدقة، ويُعدّ تحديد موقع التوصيل مطلوباً لإتمام الطلب (ويمكن بدلاً من ذلك اختياره من الخريطة). نستخدمه عند الطلب فقط ولا نتتبّع موقعك في الخلفية.',
    'الكاميرا والصور: لالتقاط أو اختيار صور المنتجات والملف الشخصي ومسح رموز QR.',
    'الإشعارات: لتنبيهك بحالة الطلب والرسائل الجديدة.',
    'يمكنك تغيير أي إذن في أي وقت من إعدادات هاتفك، علماً أن بعض الميزات (كالتوصيل بالموقع) تتأثر عند إيقافه.'
  ]),
  _PolicySection('٥. الاحتفاظ بالبيانات وحذفها', [
    'نحتفظ ببياناتك ما دام حسابك قائماً، وبسجلات الطلبات للمدة اللازمة لخدمة الطرفين وحل النزاعات.',
    'لحذف حسابك وبياناتك، أو تصحيحها، أو طلب نسخة منها، راسلنا عبر وسائل التواصل أدناه وسنعالج طلبك خلال مدة معقولة. (لا يوجد حالياً زر حذف داخل التطبيق.)'
  ]),
  _PolicySection('٦. أمان البيانات', [
    'تُنقل البيانات عبر اتصال مشفّر (HTTPS) وتُخزَّن لدى Firebase وفق قواعد وصول تحصر كل مستخدم في بياناته. ومع ذلك لا توجد وسيلة نقل أو تخزين آمنة بنسبة 100٪، فننصحك بحماية كلمة مرورك وعدم مشاركتها.'
  ]),
  _PolicySection('٧. الأطفال', [
    'سوجا غير موجّه لمن هم دون 18 عاماً، ولا نجمع عن علمٍ بيانات قاصرين. إن اكتشفت أن قاصراً أنشأ حساباً فراسلنا لنحذفه.'
  ]),
  _PolicySection('٨. التعديلات على السياسة', [
    'قد نحدّث هذه السياسة عند إضافة ميزات أو تغيّر القوانين، وسنعرض تاريخ آخر تحديث في أعلى الصفحة، ونُعلمك داخل التطبيق عند أي تغيير جوهري.'
  ]),
];

/// شاشة سياسة الخصوصية — تُفتح من الملفات الشخصية ومن شاشتي الدخول/التسجيل.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  /// يفتحها كصفحة كاملة.
  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()));

  Future<void> _launch(String url) async {
    try { await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication); } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('سياسة الخصوصية')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Text('سياسة الخصوصية', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: colors.textPrimary)),
              const SizedBox(height: 4),
              Text('آخر تحديث: $_kUpdated', style: TextStyle(fontSize: 12, color: colors.textSecondary)),
              const SizedBox(height: 14),
              Text(_kIntro, style: TextStyle(fontSize: 14, height: 1.8, color: colors.textPrimary)),
              const SizedBox(height: 8),
              for (final s in _kSections) ...[
                const SizedBox(height: 18),
                Text(s.title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: colors.primary)),
                const SizedBox(height: 8),
                for (final b in s.bullets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 9, left: 8),
                        child: Container(width: 5, height: 5, decoration: BoxDecoration(color: colors.primary, shape: BoxShape.circle)),
                      ),
                      Expanded(child: Text(b, style: TextStyle(fontSize: 13.5, height: 1.8, color: colors.textPrimary))),
                    ]),
                  ),
              ],
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.border),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('٩. تواصل معنا', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: colors.primary)),
                  const SizedBox(height: 6),
                  Text('لأي استفسار أو طلب يخص بياناتك:', style: TextStyle(fontSize: 13, color: colors.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 10, runSpacing: 8, children: [
                    OutlinedButton.icon(
                      onPressed: () => _launch('mailto:$_kEmail'),
                      icon: const Icon(Icons.email_outlined, size: 18),
                      label: const Text(_kEmail),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _launch(_kWhatsapp),
                      icon: const Icon(Icons.chat_outlined, size: 18),
                      label: const Text('واتساب'),
                    ),
                  ]),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// سطر موافقة صغير يُعرض أسفل أزرار الدخول/التسجيل (يفتح السياسة عند الضغط).
class PrivacyConsentNote extends StatelessWidget {
  const PrivacyConsentNote({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: () => PrivacyPolicyScreen.open(context),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Text.rich(
          TextSpan(style: TextStyle(fontSize: 12, height: 1.6, color: colors.textSecondary), children: [
            const TextSpan(text: 'بمتابعتك فإنك توافق على '),
            TextSpan(text: 'سياسة الخصوصية', style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
            const TextSpan(text: ' الخاصة بسوجا.'),
          ]),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
