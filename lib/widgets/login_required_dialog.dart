// نافذة «تسجيل الدخول مطلوب» للزائر — موحّدة لكل الشاشات.
// تشرح السبب صراحةً وتوفّر زراً ينقله لشاشة الدخول دون فقد سلّته أو مفضلته
// (تبقى محفوظة محلياً وتُدمج بحسابه تلقائياً عند نجاح الدخول).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/app_colors.dart';

Future<void> showLoginRequiredDialog(
  BuildContext context, {
  String message = 'لإتمام الشراء يجب تسجيل الدخول أو إنشاء حساب.',
}) {
  final auth = context.read<AuthProvider>();
  final nav = Navigator.of(context, rootNavigator: true);
  final colors = context.colors;
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تسجيل الدخول مطلوب'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(message),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.check_circle_rounded, size: 18, color: colors.success),
          const SizedBox(width: 6),
          const Expanded(child: Text('سلّتك ومفضلتك محفوظتان ولن تضيعا.', style: TextStyle(fontSize: 13))),
        ]),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('لاحقاً')),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.pop(ctx);
            // نعود لجذر التطبيق (Wrapper) ثم نبدّل الحالة لشاشة الدخول
            nav.popUntil((r) => r.isFirst);
            auth.requestLoginFromGuest();
          },
          style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40)),
          icon: const Icon(Icons.login_rounded, size: 18),
          label: const Text('الانتقال إلى تسجيل الدخول'),
        ),
      ],
    ),
  );
}
