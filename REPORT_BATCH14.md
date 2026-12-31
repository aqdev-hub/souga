# REPORT_BATCH14

> لم يُجرَ `flutter analyze` ولا build ولا اختبار جهاز (لا Flutter SDK هنا). المنفَّذ فعلاً: اختبارات Node `test/*_smoke.js` (كلها نجحت) + فحص توازن الأقواس لملفات Dart المعدّلة. الموقع الحي غير قابل للوصول من بيئتي.

## 1) حلقة دليل الشراء (السبب الجذري)
- `purchase_guide.dart`: `build()` كان يعيد `child` مباشرة عند عدم التفعيل و`Stack` عند التفعيل ⇒ تغيّر موضع الـ child في الشجرة فأُعيد إنشاء State لمحدّد الخيارات (فُقد الاختيار) ⇒ `_needsChoice` يعود true ⇒ الضغط يعيد الدليل (حلقة). الإصلاح: بنية `Stack` ثابتة دائماً.
- `cart_screen.dart`: زر الدفع بعرض كامل (كان النص يُقطع «اضغط…»)؛ نص التلميح داخل `FittedBox`.
## 2) تسريع عرض المنتجات عند الفتح
- `home_feed_service.dart` (استعلام أول صفحة مشترك ومخزّن ~45ث + تحميل مرحلي)، `main.dart` (تهيئة متوازية + `prefetch()` تسلسلي بدل التحميل المتزاحم الذي أبطأ البدء)، `home_screen.dart`.
## 3) شاشة الدخول
- مسافة أكبر بين الشعار الفرعي والمنحنى الذهبي؛ رابط الخصوصية مرفوع تحت رابط التذييل؛ ألوان/أحجام نصوص أوضح لكل ثيم (`authMuted/authHint`).
- الزخارف الذهبية: أُزيلت 4 شرائط زائدة لتطابق المرجع (الأصول `assets/images/auth/*.webp` معاد توليدها). المطابقة مع المرجع تقريبية ولم تُرَ على جهاز.
## 4) الفهرسة (Google/Bing)
- Bing: العنوان ≤60 حرفاً (`seoTitle`)، نصوص alt لكل الصور، عملة Schema = ISO (`YER`).
- IndexNow: ملف `ssg/indexnow.js` + ملف المفتاح `<key>.txt` في جذر الموقع يُنشأ عند كل بناء؛ يُرسل الجديد/المعدّل/المحذوف فقط بعد نشر ناجح؛ مسار مشرف `POST /indexnow/resubmit-all`. المفتاح الافتراضي `cbc09f60e587c42c71cceb7f05865a6a` (عام بطبيعته) ويمكن تغييره بمتغير `INDEXNOW_KEY`.
- Google لا يدعم IndexNow. خريطة الموقع: أعد إرسال `sitemap.xml` في Search Console بعد النشر (السبب الدقيق لـ«تعذّرت القراءة» غير قابل للتحقق من هنا). حصة «طلب الفهرسة» يومية ولا يمكن تجاوزها.
## 5) الريال اليمني (قديم/جديد)
- رمزان مستقلان `YERO` (قديم) و`YERN` (جديد) ⇒ لا تختلط الطلبات/المدفوعات/الأرصدة (السيرفر يعامل الرمز كنص). `YER` القديم يبقى للمنتجات الحالية مع تنبيه للبائع.
- الإضافة اليدوية: منتقي العملة + منع المتابعة عند عدم التحديد. Gemini: لا يختار النوع إلا بدليل صريح وإلا `currency=null` + `yemeniAmbiguous` ⇒ يُلوَّن الحقل ويُطلب الاختيار.
- يلزم ضبط `shippingFee` و`codMaxAmount` للرمزين الجديدين في إعدادات الطلبات إن كنتم تستخدمونهما (الافتراضي: بلا رسوم/بلا سقف).
- لا يوجد تحويل بين القديم والجديد (لم يُطلب).
## 6) صورة رئيسية مركّبة للألوان (جديد)
- Gemini هنا للتحليل النصي/البصري ولا يولّد صوراً؛ ولتوليد صورة جديدة مخاطرة بتغيير لون/شكل المنتج (تضليل للمشتري)، لذلك التركيب حتمي من صور البائع: `services/hero_composite_service.dart` (dart:ui) — المنتج بنسبته الأصلية بلون واحد + بطاقات دائرية حتى 5 للألوان الأخرى.
- زر «إنشاء صورة رئيسية تُظهر الألوان» في خطوة المعلومات الأساسية يظهر عند وجود صورتي لونين مختلفتين؛ الصور الأصلية لا تُمس. بعد «تعبئة بالذكاء الاصطناعي» أضف صور الألوان ثم اضغط الزر.
- غير مختبر على جهاز.

## الملفات
جديد: `lib/services/hero_composite_service.dart`، `souga-server/ssg/indexnow.js`، `souga-server/test/indexnow_smoke.js`
معدّل (Flutter): add_edit_product_controller, main, admin_payments_screen, email_otp_screen, forgot_password_screen, login_screen, cart_screen, home_screen, payment_proof_screen, ai_product_fill_sheet, product_form_stepper_screen, seller_earnings_screen, privacy_policy_link, ai_product_fill_service, home_feed_service, marketing_service, currencies, currency_search, auth_shell, product_form_widgets, purchase_guide + 4 أصول webp
معدّل (سيرفر): product_page.js, product_autofill.js, index.js, ssg/generate.js, ssg/deploy.js, ssg/templates.js, test/product_autofill_smoke.js
محذوف: لا شيء.

## ملحق: رسوم شحن لكل منتج + سقف COD + إصلاحات لاحقة
- حقل جديد اختياري `shippingFee` في المنتج (بعملته): يحدّده البائع في خطوة «السعر والمخزون». الحساب (سيرفر `orders.js` هو الحَكَم): لكل بائع+عملة = مجموع رسوم المنتجات المميّزة (مرة لكل منتج، لا يُضرب في الكمية)؛ المنتج بلا حقل (قديم) يأخذ رسم العملة الافتراضي `shippingFee[code]` مرة واحدة؛ 0 = شحن مجاني صريح.
- سقف الدفع عند الاستلام `codMaxAmount[code]`، والمفتاح `"*"` لباقي العملات؛ يشمل الشحن ويُطبَّق لكل بائع+عملة. الواجهة تعطّل COD مع رسالة عند تجاوزه؛ حاسب غير متأثر.
- الملفات: models/product_model, models/cart_model, providers/cart_provider, services/orders_api, controllers/add_edit_product_controller, screens/seller/product_form_stepper_screen, screens/customer/checkout_screen؛ سيرفر: orders.js, test/shipping_smoke.js.
- شطب originalPrice في السلة، وعدّاد «طلبات جديدة» يطابق التبويب (seller_dashboard_screen). إصلاح تحذيرات analyze.

## ملحق 2: ترحيل الريال اليمني غير المحدد (YER → YERN)
- سيرفر: `POST /admin/products/migrate-yemeni-currency` (أدمن، dryRun افتراضياً) في `index.js` — يحدّث `currencyCode/currencySymbol` للمنتجات ذات `YER` فقط، ثم يجدول إعادة بناء الموقع. فُحص بناء الجملة (`node --check`) فقط؛ لم يُجرَّب على Firestore حقيقي.
- تطبيق: زر في «إدارة المنتجات» (أدمن) يعرض العدد ثم ينفّذ بعد التأكيد. الطلبات السابقة والأرصدة والعملات الأخرى لا تُمس.

## ملحق 3 (23 ديسمبر)
- **صور الترحيل:** السبب أن `pubspec.yaml` يعلن `assets/images/` و`assets/images/auth/` فقط (Flutter لا يقرأ المجلدات الفرعية تلقائياً). أُضيف `assets/images/onboarding/`. وأُضيف `errorBuilder` في `customslideronboarding.dart`.
- **Gemini (سيرفر `product_autofill.js`, `product_copy.js`, `index.js`):**
  - السبب الجذري للعملة الخاطئة: `selectedCurrency` الافتراضي في النموذج = أول عملة (SAR) فكانت تبقى عندما يُرجع النموذج null. صارت العملة تُحسم حتمياً من شرح البائع (`resolveCurrency`) ولا تُخمَّن؛ عدم وجود دليل ⇒ يُلزَم البائع بالاختيار (`currencyUnclear`) ولا يمرّ سعودي بصمت. «جديد» الخاصة بالحالة لا تُحتسب عملة.
  - prompt جديد: وصف تسويقي بإيموجي وزخارف وقوائم نقاط، `productType` قبل التصنيف (تفكير قبل الاختيار)، أولوية شرح البائع، و`cleanMultiline` يحفظ الأسطر.
- **الصورة الرئيسية المركّبة:** خلفية من الصورة نفسها (تمويه) + المنتج كاملاً + بطاقات دائرية أكبر بحلقة بيضاء، بدقة أعلى (`productHiResUrl`).
- **المشاركة:** تنسيق السعر (40,000 بدل 40000.00)، بطاقة الصورة الرئيسية بلا أشرطة رمادية وشارة السعر أعلى الصورة، نص مشاركة أكثر احترافاً (خطّاف + نبذة + سعر + متجر + روابط + وسوم للقصص/الريلز).
- **جوجل:** أُضيف `sitemap-souga.xml` (نسخة باسم جديد) وسطر في `robots.txt` وترويسة في `ssg/firebase.json`.
- **العروض/الباقات (bundle):** قواعد خاصة في prompt الـ autofill (`listingType`): المكوّنات من نص البائع حصراً بعددها بلا نسيان/إضافة، تصحيح الأخطاء الإملائية الواضحة وإبقاء الكلمات اللهجية غير المؤكدة، الاسم يبدأ بـ«عرض»، الفئة (فئة العروض إن وُجدت وإلا أهم مكوّن)، خصائص spec فقط تشمل الضمان والتوصيل والاستلام بنص البائع، السعر موحّد، وصف مقسّم بعناوين. حدّ الشرح رُفع إلى 3000 حرف (تطبيق + سيرفر). لم يُجرَّب مع Gemini الحقيقي (لا شبكة هنا).

## ملحق 4 (24 ديسمبر) — الدفعة 16
**الملفات الجديدة:** `lib/utils/onboarding_assets.dart`، `assets/images/onboarding/onboarding_{one,two,three,four}_light.png`.
**المعدّلة:** `lib/widgets/custombutton.dart`، `lib/widgets/customslideronboarding.dart`، `lib/services/share_options_sheet.dart`، `lib/services/imagekit_service.dart`، `lib/services/ai_assistant_service.dart`، `lib/screens/customer/product_detail_screen.dart`، `lib/screens/customer/search_screen.dart`؛ سيرفر: `product_autofill.js`، `index.js`، `ssg/static-base/index.html`، `test/product_autofill_smoke.js`.
**المحذوفة:** `assets/images/onboarding/onboarding{one,two,three,four}.png` (نسخ فاتحة صغيرة استُبدلت بملفات `_light`).

1. **الترحيب:** «التالي/ابدأ الآن» ⇒ `loginAsGuest()` كالتخطي. الصور تُحمَّل عبر AssetManifest بحسب الثيم الفعلي، وتتسامح مع أي امتداد/تسمية (`dark`/`light`/`one..four`)، وتُعرض أيقونة بديلة بدل أيقونة الخطأ.
2. **العملة (الجذر):** `safeCurrencies` كان يرفض `YERO/YERN` (أربعة أحرف) ⇒ تُعدَّل إلى `{3,4}`؛ ومحلّل لهجات أوسع («2750 قديم»، «بالقديم»، «ريال جديد»).
3. **الفئات:** اختبار مطابقة صارم (النوع+الجمهور+الاستخدام) وإلزام `rootCategoryId + newSubcategory` عند عدم التطابق، مع قبول اسم الجذر بدل معرّفه.
4. **اسم العلامة (سوجا):** يُبقى كما كتبه البائع ولا يُحذف عند إعادة صياغة الاسم.
5. **الاقتصاص:** السبب المرجّح تحويل ImageKit `w+h` بلا `c-at_max` + تدرّج الريل فوق أعلى الصورة. الآن كل تنزيلات المشاركة `c-at_max` (بلا قص) ولا تدرّج فوق الصور.
6. **الريل:** 5 فريمات (Hook/معرض/مزايا من الوصف الفعلي/لماذا سوجا/CTA+QR) والأخير يوجّه إلى الرابط في الوصف؛ الوصف نظيف بلا تعليمات.
7. **Bing:** عنوان الرئيسية 35 حرفاً (كان 75) والوصف 101.
8. **اسأل سوجا:** سياق أغنى (حالة/مخزون/خصائص/شحن) + سجل محادثة + موجّه استدلالي بلا حد 60 كلمة، مع قاعدة صدق لحقائق المنتج.
9. **السرعة:** البحث يحمّل المجموعة مرة (ذاكرة/كاش Firestore/سيرفر) ثم يفلتر محلياً فوراً بتطبيع عربي وكلمات متعددة، وإلغاء النتائج القديمة.
**لم يُنفَّذ هنا:** `flutter analyze`/build/اختبار جهاز؛ اختبارات Node فقط + فحص الأقواس.

## ملحق 5 (27 ديسمبر) — الدفعة 17
**ملفات تطبيق جديدة:** `lib/utils/option_labels.dart`، `lib/services/server_clock.dart`، `lib/services/offer_service.dart`، `lib/services/fx_service.dart`، `lib/widgets/offer_widgets.dart`، `lib/screens/seller/offer_sheet.dart`، `lib/screens/seller/currency_convert_sheet.dart`، `lib/screens/admin/admin_fx_screen.dart`.
**ملفات تطبيق معدّلة:** `lib/models/product_model.dart`، `lib/models/cart_model.dart`، `lib/providers/cart_provider.dart`، `lib/services/orders_api.dart`، `lib/services/imagekit_service.dart`، `lib/controllers/add_edit_product_controller.dart`، `lib/screens/customer/{checkout_screen,cart_screen,product_detail_screen}.dart`، `lib/screens/seller/{product_form_stepper_screen,ai_product_fill_sheet,seller_products_screen,add_product_screen}.dart`، `lib/screens/admin/admin_dashboard_screen.dart`، `lib/widgets/{product_card,customslideronboarding,order_list_tools}.dart`، `lib/main.dart`.
**سيرفر جديد (داخل `souga-server/`):** `offer.js`، `fx.js`، `variant_labels.js`، `test/{offer,fx,variant_labels}_smoke.js`.
**سيرفر معدّل:** `orders.js`، `index.js`، `product_autofill.js`، `ssg/static-base/index.html`، `test/{shipping,p11,product_autofill}_smoke.js`.
**محذوف:** لا شيء.

1. **الشحن:** الأعلى + 40٪ من البقية (`shippingExtraPercent` في `app_config/orders`، الافتراضي 40). لكل بائع+عملة رحلة واحدة. ثلاثة منتجات برسم متساوٍ X ⇒ 1.8X؛ ثلاثة بالرسم الافتراضي D ⇒ 1.8D. **تغيّر سلوك:** رسم افتراضي لعدة منتجات قديمة كان يُحتسب مرة واحدة، فصار يُحتسب لكل منتج مميّز (الأعلى + 40٪ للبقية).
2. **الترحيب:** الصور الداكنة تُعرض داخل بطاقة داكنة في الثيم الفاتح عند غياب نسخة `_light`. السبب الفعلي لم أستطع التحقق منه (راجع الرد).
3. **Gemini:** حدّ الصور 20 (تطبيق + سيرفر)، منهجية رؤية (فحص كل صورة، النص المطبوع على العبوة مصدر موثوق، قواعد ألوان، حقل `imageNotes`). التعبئة تعمل عند **التعديل** بحدود آمنة: الاسم/الوصفان + خصائص وصفية فارغة فقط + صور جديدة؛ لا تلمس الفئة/السعر/العملة/المخزون/الخيارات. اختيار عدة صور دفعة واحدة في المعرض. قائمة النماذج: أُوقفت `gemini-2.0-*` في 2026-06-01، والافتراضي الجديد قابل للتجاوز بمتغير `GEMINI_MODELS` (أسماؤه غير مجرَّبة على الواجهة الحية).
4. **تسميات الخصائص في الطلب:** الخادم يخزّن الآن تسميات عربية (`variant_labels.js`) مع `variantOptionIds` الخام؛ والعميل يجمّل الطلبات القديمة عند العرض (`prettyVariantOptions`).
5. **المصارفة:** `app_config/fx` (يكتبه الخادم): أسعار عامة تتجدد (open.er-api ← fawazahmed0 ← `FX_API_KEY` اختياري)، والريال اليمني قديم/جديد يحدّده المشرف يدوياً من «أسعار صرف الريال اليمني» (لا يوجد مصدر عام موثوق)، ويتوقف التحويل إن مضى 14 يوماً بلا تحديث. عند تغيير عملة منتج له أسعار تظهر ورقة: تحويل الأسعار (السعر، قبل الخصم، الشحن، أسعار الخيارات) مع عرض السعر والمصدر والعمر، أو تغيير الرمز فقط. التحويل من `YER` غير المحدد مرفوض. لم تُجرَّب المصادر العامة من هنا (لا شبكة).
6. **العرض الخاص:** `offerPercent` (1..90) + `offerStartsAt` + `dealEndsAt` (الحقل القديم). السعر المخزَّن يبقى العادي؛ سعر العرض يُحسب عند القراءة (`ProductModel`) وعلى الخادم عند الطلب (`offer.js` ← `orders.js`) بساعة الخادم، فينتهي تلقائياً بلا مهام خلفية ويُسجَّل `regularPrice/offerPercent` في سطر الطلب. العدّاد يستخدم `ServerClock` (`GET /time`). واجهة: بانر صفحة المنتج (أيام/ساعات/دقائق/ثواني، تدرّج إلحاح، نبض في الساعة الأخيرة يحترم «تقليل الحركة»)، شارة + عدّاد مصغّر في البطاقة، السلة تعود للسعر العادي عند الانتهاء، وورقة البائع (نسبة + مدة + معاينة + تمديد + إنهاء). منتجات `dealEndsAt` القديمة بلا نسبة تبقى كما هي. لا مخزون وهمي ولا تجديد تلقائي للعدّاد عمداً.
**مستندات لوحة الإدارة/النشر:** رفع ملفات `souga-server/` إلى GitHub ثم نشر Render؛ ضبط `app_config/fx` (YERN/YERO) من شاشة الإدارة قبل استخدام المصارفة.
**لم يُنفَّذ هنا:** `flutter analyze`/build/اختبار جهاز؛ اختبارات Node (`test/*_smoke.js` كلها) + فحص الأقواس فقط.

**الإصدار:** رُفع من `1.4.0+9` إلى `1.5.0+10` (`pubspec.yaml` + القيم الاحتياطية في `update_service.dart`). لا بد أن يطابق ملف الـ APK المرفوع هذا الرقم، وإلا ظهر التحديث لمن ثبّته.

## ملحق 6 (31 ديسمبر) — الدفعة 18 (الإصدار 1.5.1+11)

**الصفحة الرئيسية وبطاقات المنتجات**
- قسمان مستقلان: «عروض خاصة ⚡» (نسبة % + عدّاد حقيقي بساعة السيرفر) و«عروض اليوم 🔥» (خصم ثابت بسعر قبل الخصم). القسم الفارغ يختفي بمسافته. المنتج ذو العرض الحيّ لا يتكرر في القسمين.
- بطاقة المنتج أُعيد تصميمها: اسم بسطرين بارتفاع ثابت، سعر ضمن FittedBox (لا تداخل ولا overflow للسعر القديم)، سطر ثانوي موحّد، وعدّاد مصغّر أسفل يسار صورة بطاقة العرض.

**المشاركة والإعلان**
- منشور/ستوري/ريل للعرض الخاص: شريط «عرض خاص −X٪» + السعر السابق + موعد الانتهاء الحقيقي (بلا كميات وهمية).
- جميع أنواع المشاركة (عروض وعادية) فيها توجيه قصير على الصورة وفي النص: منشور «الرابط في الوصف…»، ستوري «اضغط الرابط…»، ريل «الرابط في وصف الريل • حمّل التطبيق»، ونص يختلف للعرض/العادي/الستوري.
- `/generate-ad` يدعم `offerPercent` و`regularPrice` و`offerEndsText` (وبصمة كاش مستقلة للعرض).

**ذكاء سوجا**
- تعديل موجَّه جديد: `POST /ai-edit-product` — عمليات محدودة ومُتحقَّق منها: addValues, editValue, setSpec, setText, addImages. لا حذف ولا سعر/كمية/عملة/فئة.
- التطبيق: `AiProductFillService.edit` + `aiCurrentSnapshot` + `applyAiEditOps` (تعديل القيمة بنفس id فتبقى التركيبات والطلبات سليمة) + واجهة: في وضع التعديل النص المكتوب = التعليمة.
- صورة اللون الأول: إن اختارها النموذج رئيسية تُربط أيضاً بلونها كمدخل مستقل؛ تغيير الرئيسية لا يغيّرها.

**الصورة الرئيسية المركّبة**
- لون المنتج الكبير = لون الرئيسية المختارة قبل الضغط (مطابقة صورة لون ← `heroColorValueId` ← أول لون). إعادة الإنشاء تعود لمصدر المركّبة السابقة.
- حتى 10 ألوان: صف واحد حتى 5 (كما كان)، وصفّان بعده بنفس قطر الدوائر؛ المنتج بنسبته دون تشويه.

**ملفات**
- جديدة: لا شيء في Flutter. الخادم: لا ملفات جديدة في هذه الدفعة.
- معدّلة (Flutter): add_edit_product_controller, product_model, admin_products_screen, home_screen, product_detail_screen, ai_product_fill_sheet, product_form_stepper_screen, seller_products_screen, ai_product_fill_service, hero_composite_service, home_feed_service, marketing_service, share_options_sheet, offer_widgets, product_card, update_service, pubspec.yaml.
- معدّلة (خادم): index.js, product_autofill.js, test/product_autofill_smoke.js (+ ما رُفع سابقاً: orders.js, offer.js, fx.js, variant_labels.js, ssg/static-base/index.html).
- محذوفة: لا شيء.

**الاختبار (بصدق):** نجحت 16 ملف smoke للخادم + فحص الأقواس. لم يُشغَّل `flutter analyze` ولا build ولا جهاز.
