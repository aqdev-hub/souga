#!/usr/bin/env python3
# مصدر واحد لنص سياسة الخصوصية: يولّد
#   1) lib/screens/shared/privacy_policy_screen.dart  (داخل التطبيق)
#   2) <server>/ssg/static-base/privacy.html           (رابط عام لمتجر Uptodown)
# الاستخدام: python3 tools/gen_privacy.py <مسار souga-server>
import sys, html, os
UPDATED = '2 ديسمبر 2026'
EMAIL = 'sba849198@gmail.com'
WA = 'https://wa.me/967778942829'
INTRO = ('سوجا (Souga) سوق إلكتروني عربي يربط البائعين بالمشترين. نوضّح في هذه الصفحة بشفافية ما نجمعه '
         'من بيانات، ولماذا، ومع من تُعالَج، وما هي خياراتك. باستخدامك التطبيق أو إنشاء حساب فيه فإنك تقرّ بقراءة هذه السياسة.')
S = [
 ('١. البيانات التي نجمعها', [
  'بيانات الحساب: الاسم، البريد الإلكتروني، كلمة المرور (تُدار عبر Firebase Authentication ولا نراها)، ورقم الهاتف إن أدخلته. عند الدخول بحساب Google نستلم الاسم والبريد وصورة الحساب.',
  'بيانات التوصيل والطلبات: العنوان وملاحظاته والموقع الجغرافي (إحداثيات) عند منحك إذن الموقع لتحديد مكان التوصيل، ومحتوى الطلبات وحالتها وطريقة الدفع المختارة.',
  'محتوى تنشئه أنت: صور ومنتجات البائع وأوصافها وأسعارها، التقييمات، والمحادثات بين المشتري والبائع.',
  'بيانات تقنية: رمز الإشعارات (FCM) لإرسال تنبيهات الطلبات، ونوع الجهاز وإصدار التطبيق لأغراض الدعم والتحديث.',
 ]),
 ('٢. كيف نستخدم بياناتك', [
  'تشغيل الخدمة: إنشاء الحساب وإتمام الطلبات وتوصيلها وعرض المنتجات والتواصل بين الأطراف.',
  'إرسال رسائل التحقق (رمز البريد) وإشعارات الطلبات والرسائل.',
  'تحسين التطبيق ومنع الاحتيال وإساءة الاستخدام وتقديم الدعم.',
  'لا نبيع بياناتك الشخصية ولا نؤجّرها لأي جهة، ولا نعرض إعلانات مستهدفة.',
 ]),
 ('٣. مع من نشارك البيانات', [
  'البائع: عند إتمام طلب يصل إلى البائع اسمك ورقم هاتفك وعنوان التوصيل (وموقعك إن حدّدته) بالقدر اللازم لتجهيز الطلب وتوصيله.',
  'مزوّدو الخدمة الذين يعالجون البيانات نيابةً عنا: Google Firebase (المصادقة وقاعدة البيانات والإشعارات)، ImageKit (استضافة الصور)، Render (تشغيل خادم التطبيق)، وخدمات إرسال البريد (Brevo / Resend / Gmail) لرسائل التحقق.',
  'خدمات الذكاء الاصطناعي: عند استخدام ميزات مثل المساعد الذكي أو كتابة وصف المنتج أو الإعلان يُرسَل نص المنتج وصوره (أو سؤالك) إلى Google Gemini لمعالجته وإرجاع النتيجة فقط.',
  'الجهات القانونية: قد نفصح عن بيانات إذا طُلب ذلك بموجب القانون أو لحماية حقوق المستخدمين وسلامتهم.',
 ]),
 ('٤. الأذونات التي يطلبها التطبيق', [
  'الموقع: نطلب إذن الموقع عند إتمام الطلب لتحديد موقع التوصيل بدقة، ويُعدّ تحديد موقع التوصيل مطلوباً لإتمام الطلب (ويمكن بدلاً من ذلك اختياره من الخريطة). نستخدمه عند الطلب فقط ولا نتتبّع موقعك في الخلفية.',
  'الكاميرا والصور: لالتقاط أو اختيار صور المنتجات والملف الشخصي ومسح رموز QR.',
  'الإشعارات: لتنبيهك بحالة الطلب والرسائل الجديدة.',
  'يمكنك تغيير أي إذن في أي وقت من إعدادات هاتفك، علماً أن بعض الميزات (كالتوصيل بالموقع) تتأثر عند إيقافه.',
 ]),
 ('٥. الاحتفاظ بالبيانات وحذفها', [
  'نحتفظ ببياناتك ما دام حسابك قائماً، وبسجلات الطلبات للمدة اللازمة لخدمة الطرفين وحل النزاعات.',
  'لحذف حسابك وبياناتك، أو تصحيحها، أو طلب نسخة منها، راسلنا عبر وسائل التواصل أدناه وسنعالج طلبك خلال مدة معقولة. (لا يوجد حالياً زر حذف داخل التطبيق.)',
 ]),
 ('٦. أمان البيانات', [
  'تُنقل البيانات عبر اتصال مشفّر (HTTPS) وتُخزَّن لدى Firebase وفق قواعد وصول تحصر كل مستخدم في بياناته. ومع ذلك لا توجد وسيلة نقل أو تخزين آمنة بنسبة 100٪، فننصحك بحماية كلمة مرورك وعدم مشاركتها.',
 ]),
 ('٧. الأطفال', [
  'سوجا غير موجّه لمن هم دون 18 عاماً، ولا نجمع عن علمٍ بيانات قاصرين. إن اكتشفت أن قاصراً أنشأ حساباً فراسلنا لنحذفه.',
 ]),
 ('٨. التعديلات على السياسة', [
  'قد نحدّث هذه السياسة عند إضافة ميزات أو تغيّر القوانين، وسنعرض تاريخ آخر تحديث في أعلى الصفحة، ونُعلمك داخل التطبيق عند أي تغيير جوهري.',
 ]),
]
CONSENT = '''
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
'''

def dart_str(t): return "'" + t.replace('\\','\\\\').replace("'", "\\'").replace('$','\\$') + "'"

def gen_dart():
    items = ',\n'.join("  _PolicySection(%s, [\n%s\n  ])" % (dart_str(t), ',\n'.join('    '+dart_str(b) for b in bs)) for t, bs in S)
    return f"""// ⚠️ ملف مُولَّد من tools/gen_privacy.py — لا تعدّله يدوياً؛ عدّل المصدر وأعد التوليد
// (يُولَّد معه ssg/static-base/privacy.html في السيرفر ليبقى النصان متطابقين).
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../utils/app_colors.dart';

const String kPrivacyPolicyUrl = 'https://souga-5fdb3.web.app/privacy';
const String _kUpdated = {dart_str(UPDATED)};
const String _kEmail = {dart_str(EMAIL)};
const String _kWhatsapp = {dart_str(WA)};

class _PolicySection {{
  final String title;
  final List<String> bullets;
  const _PolicySection(this.title, this.bullets);
}}

const String _kIntro = {dart_str(INTRO)};

const List<_PolicySection> _kSections = [
{items},
];

/// شاشة سياسة الخصوصية — تُفتح من الملفات الشخصية ومن شاشتي الدخول/التسجيل.
class PrivacyPolicyScreen extends StatelessWidget {{
  const PrivacyPolicyScreen({{super.key}});

  /// يفتحها كصفحة كاملة.
  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()));

  Future<void> _launch(String url) async {{
    try {{ await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication); }} catch (_) {{}}
  }}

  @override
  Widget build(BuildContext context) {{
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
  }}
}}
""" + CONSENT

def gen_html():
    sec = ''.join('<section><h2>%s</h2><ul>%s</ul></section>' % (html.escape(t), ''.join('<li>%s</li>' % html.escape(b) for b in bs)) for t, bs in S)
    return f"""<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="robots" content="index, follow">
<title>سياسة الخصوصية — سوجا Souga</title>
<meta name="description" content="سياسة الخصوصية لتطبيق سوجا: ما نجمعه من بيانات ولماذا ومع من نشاركه وخياراتك.">
<link rel="canonical" href="https://souga-5fdb3.web.app/privacy">
<link rel="icon" type="image/svg+xml" href="/favicon.svg">
<meta name="theme-color" content="#C8102E">
<style>
:root{{--c:#C8102E;--bg:#f7f7f8;--card:#fff;--tx:#1c1c21;--tx2:#5d5d68;--bd:#e4e4e9}}
@media(prefers-color-scheme:dark){{:root{{--bg:#121214;--card:#1b1b1f;--tx:#f1f1f3;--tx2:#a4a4ae;--bd:#2c2c32}}}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--bg);color:var(--tx);font-family:system-ui,-apple-system,"Segoe UI",Tahoma,Arial,sans-serif;line-height:1.9}}
header{{background:var(--c);color:#fff;padding:18px 20px}}header .in{{max-width:820px;margin:auto;display:flex;align-items:center;gap:10px;font-weight:700;font-size:18px}}
header img{{width:32px;height:32px;border-radius:8px}}
main{{max-width:820px;margin:24px auto;padding:0 16px 40px}}
.card{{background:var(--card);border:1px solid var(--bd);border-radius:16px;padding:22px 24px}}
h1{{margin:0 0 4px;font-size:26px}}.meta{{color:var(--tx2);font-size:13px;margin-bottom:14px}}
h2{{color:var(--c);font-size:18px;margin:26px 0 6px}}ul{{margin:0;padding-inline-start:20px}}li{{margin-bottom:6px;font-size:15px}}
a{{color:var(--c)}}footer{{text-align:center;color:var(--tx2);font-size:12px;padding:20px}}
</style>
</head>
<body>
<header><div class="in"><img src="/favicon-96x96.png" alt=""><span>سوجا Souga</span></div></header>
<main><div class="card">
<h1>سياسة الخصوصية</h1>
<div class="meta">آخر تحديث: {UPDATED}</div>
<p>{html.escape(INTRO)}</p>
{sec}
<section><h2>٩. تواصل معنا</h2><ul>
<li>البريد الإلكتروني: <a href="mailto:{EMAIL}">{EMAIL}</a></li>
<li>واتساب: <a href="{WA}">{WA}</a></li></ul></section>
</div></main>
<footer>© سوجا Souga — <a href="/">الصفحة الرئيسية</a></footer>
</body></html>
"""
if __name__ == '__main__':
    server = sys.argv[1]
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    open(os.path.join(root, 'lib/screens/shared/privacy_policy_screen.dart'), 'w', encoding='utf-8').write(gen_dart())
    open(os.path.join(server, 'ssg/static-base/privacy.html'), 'w', encoding='utf-8').write(gen_html())
    print('ok')
