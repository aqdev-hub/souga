# REPORT_BATCH13
## الفحص الفعلي
تم: اختبارات Node `test/*_smoke.js` (كلها نجحت) + فحص توازن الأقواس.
**لم يتم:** `flutter analyze` / build / اختبار جهاز (لا يوجد Flutter SDK هنا). افحص قبل النشر.

## ما تغيّر
- **الألوان**: لوحة الثيم الفاتح المعتمدة (سماوي) في `app_colors.dart` + `app_theme.dart` + إزالة ألوان خام في home/profile/onboarding_overlay/admin_users. الداكن (قرمزي) دون تغيير. ألوان العلامات (جوجل/واتساب) وبعض الدلالية بقيت ثابتة عمداً.
- **زخارف الدخول**: أصول WebP جديدة (header/footer/bag/cart/underline لكل ثيم) + `auth_logo.webp` بخلفية شفافة؛ `auth_art.dart` و`auth_shell.dart` محدّثان. تم حذف `auth_underline.webp` القديم ولا توجد رسومات Painter قديمة. `tools/auth_art_gen` استُبدلت بالمولّد الجديد.
- **وضع الزائر**: بعد الترحيب → زائر مباشرة (يُحفظ). حذف زر «تصفح بدون تسجيل». الزائر يضيف للسلة والمفضلة محلياً؛ عند «إتمام الطلب» تظهر نافذة صريحة بزر «الانتقال إلى تسجيل الدخول». شاشة الدخول فيها سهم رجوع للتصفح. عند الدخول تُدمج سلة ومفضلة الزائر في الحساب (CartProvider.bindUser / FavoritesProvider.syncGuestToUser). الإعجاب والمحادثة ما زالا للمسجلين.
- **شراء الآن** يفتح السلة مباشرة بحركة انزلاق/تلاشي ويتابع الإرشاد لزر الإتمام.
- **إرشاد الشراء**: إطار الخيارات خارج المحتوى (لا يقطع الألوان ولا يلامس «اللون:»)، الشارة والنص في جهة البداية بلا انعكاس، سهم قصير يشير للإطار، والخطوة الثانية تحيط بصف الأزرار كله.
- **Gemini**: حتى 15 صورة (عميل + خادم)، تعليمات تمييز الخصائص الثابتة/الاختيارية، وسلوك واضح بلا شرح (الصور فقط)، `maxOutputTokens` 6000، رفع الصور 5 دفعة واحدة.
- **سرعة الإقلاع**: تهيئة Firebase + رقم النسخة + فحص الترحيب بالتوازي، وتسخين تغذية الرئيسية قبل بناء الواجهة.

## ملفات
جديد: `lib/widgets/login_required_dialog.dart`, `assets/images/auth/auth_logo.webp`, `auth_underline_{dark,light}.webp`
محذوف: `assets/images/auth/auth_underline.webp`
معدّل: main, auth/cart/favorites providers, wrapper, onboarding, login_screen, cart/favorites/profile/product_detail/home screens, ai_product_fill_sheet, auth_art/auth_shell/purchase_guide/product_card/onboarding_overlay, app_colors/app_theme, admin_users_screen, بقية WebP الزخارف، `tools/auth_art_gen/*`.
الخادم (`souga-server/`): `product_autofill.js`, `index.js` (ارفعهما إلى GitHub لينشرهما Render).
لا تغييرات على Firestore Rules.
