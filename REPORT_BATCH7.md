# REPORT_BATCH7 — نسبة الظهور + إشعارات نظام للمحادثات

## ما تم
### 1) نسبة الظهور (المدير)
- السبب: الشريط أُزيل عند نقل التعديل إلى `ProductFormStepperScreen`، والرئيسية لم تكن تستخدم `displayWeight` أصلاً في الترتيب.
- `lib/screens/admin/admin_products_screen.dart`: زر «الظهور» + حوار شريط 1–10 يكتب `products/{id}.displayWeight` (الأدمن مسموح له بالتحديث في القواعد؛ لا تغيير في القواعد).
- `lib/screens/customer/home_screen.dart`: ترتيب كل صفحة محمّلة (12) تنازلياً بالـdisplayWeight مع ثبات الأحدث بين المتساوين. المنتجات القديمة بلا الحقل = 5.
- **حد معروف:** الترتيب داخل الصفحة وليس عالمياً (لم نستخدم orderBy على الحقل حتى لا تُستبعد المنتجات القديمة). الترتيب العالمي الكامل يتطلب ترحيل بيانات + فهرس.

### 2) إشعارات المحادثة على شاشة الهاتف
التشخيص: خط الإرسال (chat_service → /notify-user → FCM) موجود، لكن:
- القناة `souga_high` لم تكن تُنشأ في أي كود أندرويد (التعليق في الخدمة كان يقول MainActivity وهو غير صحيح) → النظام يستخدم قناة احتياطية بلا انبثاق.
- لا صلاحية `POST_NOTIFICATIONS` (أندرويد 13+)، ولا أيقونة `ic_notification` (الخادم يشير إليها).
- خنق 15ث لكل غرفة كان **يُسقط** الرسائل، ومهلة 20ث قد لا تكفي لاستيقاظ Render.
التعديلات:
- `MainActivity.kt`: إنشاء قناتين عاليتي الأهمية `souga_high` و`souga_chat`.
- `AndroidManifest.xml`: POST_NOTIFICATIONS، أيقونة/لون/قناة افتراضية لـFCM.
- جديد: `res/drawable/ic_notification.xml` (فقاعة أحادية اللون — استبدلها بشعارك الأحادي عند الرغبة)، `res/values/souga_notification_colors.xml`.
- `push_notification_service.dart`: إلغاء الإسقاط، مهلة 45ث + محاولة ثانية، تتبع `activeChatRoomId`.
- `chat_screen.dart`: يضبط/يصفّر `activeChatRoomId` فلا يظهر بانر لرسالة المحادثة المفتوحة.
- الخادم `push.js` (+`channelId`, `CHAT_CHANNEL_ID`) و`index.js` (chat → قناة souga_chat، tag لكل غرفة لدمج الإشعارات، العنوان = اسم المرسل). اختبار جديد `test/push_chat_smoke.js`.

## الاختبارات (بصدق)
- Node: push_chat_smoke, orders_legacy_smoke, product_copy_smoke ناجحة؛ `node -c index.js` سليم.
- فحص توازن الأقواس لملفات Dart/Kotlin المعدلة: سليم.
- **لم يُجرَ** flutter analyze/build ولا اختبار على جهاز (لا يوجد Flutter SDK هنا).

## خطوات النشر
1. السيرفر: انشر `push.js` و`index.js` على Render (الملفات في ZIP تحت `souga-server/`).
2. التطبيق: `flutter pub get` ثم `flutter analyze` ثم **أعد بناء APK** (تغييرات native). على أندرويد 13+ يظهر طلب إذن الإشعارات عند أول تشغيل (يُطلب أصلاً عبر requestPermission).
3. إن كان عندك مجلد `android/app/src/main/res` فادمج الملفين الجديدين فيه (أسماؤهما لا تتعارض مع الموجود عادةً).
4. حدّ بنيوي: الإشعار يُطلق من تطبيق المرسل (لا Cloud Functions)، فيعتمد على اتصال المرسل. الحل الأمتن لاحقاً: Cloud Function على `chat_rooms/*/messages` onCreate — يحتاج خطة Blaze ونشراً.
5. iOS: غير مُعدّ هنا (APNs/Capabilities) — لم يُفحص.
