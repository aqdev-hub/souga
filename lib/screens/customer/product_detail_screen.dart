// lib/screens/customer/product_detail_screen.dart

import '../../utils/option_labels.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../../widgets/login_required_dialog.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/product_model.dart';
import '../../models/review_model.dart';
import '../../models/product_variant_model.dart';
import '../../models/product_option_ref_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../repositories/variant_repository.dart';
import '../../controllers/product_gallery_controller.dart';
import '../../services/ai_assistant_service.dart';
import '../../services/reviews_service.dart';
import '../../services/imagekit_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/product_card.dart';
import '../../widgets/purchase_guide.dart';
import '../../services/purchase_guide_flow.dart';
import '../../widgets/product/product_gallery_view.dart';
import '../../widgets/product/product_gallery_thumbnail_bar.dart';
import '../../services/chat_service.dart';
import '../shared/chat_screen.dart';
import 'cart_screen.dart';
import '../../services/share_options_sheet.dart';
import '../../utils/currencies.dart';
import '../../widgets/offer_widgets.dart';

// ── ثوابت الروابط ─────────────────────────────────────────────────────────────


class ProductDetailScreen extends StatefulWidget {
  final ProductModel product;
  const ProductDetailScreen({super.key, required this.product});
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

enum _GuideStep { none, options, purchase }

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  // ✅ محرك المعرض الجديد — يحل محل _imgIndex اليدوي القديم بالكامل.
  // يعمل تلقائياً مع أي منتج (قديم بصورة واحدة، أو جديد بفيديو/متغيرات)
  // عبر product.effectiveGallery المبني في ProductModel نفسه.
  late final ProductGalleryController _galleryController;
  int _qty = 1;

  // ✅ Variant Selector — التركيبة المطابقة حالياً لاختيارات المستخدم
  // (null إن كان المنتج بلا متغيرات، أو لم تكتمل الاختيارات بعد، أو لم
  // تُطابق أي SKU حقيقي في subcollection variants).
  ProductVariantModel? _selectedVariant;

  // ✅ إرشاد الشراء (7.3): المحرّك (AnimationController) داخل PurchaseGuide نفسه.
  final GlobalKey _optionsKey = GlobalKey();
  final GlobalKey _buyKey = GlobalKey();
  _GuideStep _guideStep = _GuideStep.none;

  // يلزم اختيار إن كان المنتج متعدد الخيارات ولم تتحدد تركيبة مطابقة بعد
  // (تشمل الخصائص ذات القيمة الواحدة المحدّدة تلقائياً).
  bool get _needsChoice => widget.product.hasVariants && _selectedVariant == null;

  void _setGuide(_GuideStep step) {
    if (_guideStep == step) return;
    setState(() => _guideStep = step);
  }

  void _scrollTo(GlobalKey k) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = k.currentContext;
      if (ctx == null || !mounted) return;
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          alignment: 0.3);
    });
  }

  /// محاولة شراء/إضافة قبل أي اختيار من المستخدم → الخطوة الأولى من الإرشاد.
  void _guideToOptions() {
    // يبدأ الإرشاد العام: يستمر بعد هذه الشاشة حتى نجاح الطلب.
    PurchaseGuideFlow.instance.start();
    _setGuide(_GuideStep.options);
    _scrollTo(_optionsKey);
  }

  /// اختار المستخدم خياراً: تنتهي الخطوة 1، وتبدأ الخطوة 2 (أزرار الشراء)
  /// فقط إن كان الإرشاد قد بدأ فعلاً.
  void _onUserSelected() {
    if (_guideStep == _GuideStep.options) {
      _setGuide(_GuideStep.purchase);
      _scrollTo(_buyKey);
    }
  }

  /// السعر الفعلي المعروض — سعر التركيبة المختارة إن وُجدت متغيرات،
  /// وإلا سعر المنتج الأساسي كما كان دائماً (Fallback كامل للمنتجات القديمة).
  double get _effectivePrice =>
      (widget.product.hasVariants && _selectedVariant != null)
          ? widget.product.offerPriceFor(_selectedVariant!.price) // ✅ العرض الخاص يُطبَّق على سعر التركيبة
          : widget.product.price;

  /// السعر العادي للوحدة المختارة (قبل العرض الخاص) — لسطر السلة وحساب التوفير.
  double get _regularUnit =>
      (widget.product.hasVariants && _selectedVariant != null)
          ? _selectedVariant!.price
          : widget.product.regularPrice;

  /// السعر قبل الخصم للعرض فقط (الخادم يعتمد `price` دائماً): للتركيبة المختارة إن وُجدت
  /// متغيرات، وإلا للمنتج نفسه. 0 = لا خصم. أثناء العرض الخاص الفعّال: المشطوب = السعر العادي.
  double get _displayOriginal {
    if (widget.product.isOfferLive && _effectivePrice < _regularUnit) return _regularUnit;
    if (widget.product.hasVariants) {
      final v = _selectedVariant;
      return (v != null && v.originalPrice > v.price) ? v.originalPrice : 0;
    }
    return widget.product.hasDiscount ? widget.product.originalPrice! : 0;
  }

  /// المخزون الفعلي — مخزون التركيبة المختارة تحديداً (وليس مخزون المنتج
  /// العام) عندما توجد متغيرات؛ صفر إن لم يُحدَّد بعد اختيار كامل.
  int get _effectiveStock => widget.product.hasVariants
      ? (_selectedVariant?.stock ?? 0)
      : widget.product.stock;

  /// هل الشراء ممكن الآن؟ (تُستخدم لتفعيل/تعطيل أزرار السلة والشراء).
  bool get _canPurchase => widget.product.hasVariants
      ? (_selectedVariant != null && _selectedVariant!.isActive && _selectedVariant!.stock > 0)
      : widget.product.stock > 0;

  void _onVariantResolved(ProductVariantModel? variant) {
    if (variant?.id == _selectedVariant?.id) return; // لا تغيير فعلي
    setState(() {
      _selectedVariant = variant;
      final maxQty = _effectiveStock;
      if (_qty > maxQty) _qty = maxQty > 0 ? 1 : 1;
    });
  }

  /// ✅ Snapshot تسميات (وليس ids) للتركيبة المختارة حالياً — يُستخدَم عند
  /// الإضافة للسلة حتى يبقى عرض السلة صحيحاً للأبد حتى لو تغيّر تعريف
  /// الخاصية (attribute_definitions) أو حُذفت قيمة منها لاحقاً في Firestore.
  /// يُعيد null لمنتج بلا متغيرات (لا شيء لعرضه في السلة إضافةً للاسم).
  Map<String, String>? _buildVariantLabelSnapshot() {
    final variant = _selectedVariant;
    if (variant == null) return null;
    final result = <String, String>{};
    for (final key in widget.product.variantKeys) {
      final valueId = variant.optionValues[key];
      if (valueId == null) continue;
      final refs = widget.product.optionSets[key] ?? const [];
      final match = refs.where((r) => r.valueId == valueId);
      final label = match.isNotEmpty ? match.first.label : valueId;
      result[prettyAttrName(key) ?? attributeDisplayLabel(key)] = prettyOptionValue(label) ?? label;
    }
    return result.isEmpty ? null : result;
  }

  @override
  void initState() {
    super.initState();
    _galleryController = ProductGalleryController(product: widget.product);
    // ✅ منتج بلا أي تقييمات → توليد 10 تقييمات تمهيدية ذكية في الخلفية.
    // صامت تماماً من منظور المستخدم؛ الخادم يضمن عدم التكرار حتى لو فتح
    // عدة مستخدمين نفس المنتج في نفس اللحظة تقريباً، وتغطي هذه الخطوة
    // المنتجات القديمة (عند أول زيارة لها بعد هذه الميزة) والجديدة معاً.
    if (widget.product.reviewCount == 0) {
      unawaited(AiAssistantService.generateSeedReviews(productId: widget.product.id));
    }
  }

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  void _requireLogin([String? msg]) {
    showLoginRequiredDialog(context, message: msg ?? 'للقيام بذلك يجب إنشاء حساب وتسجيل الدخول.');
  }



  // ── فتح نافذة خيارات المشاركة ────────────────────────────────────────────
  Future<void> _shareProduct() async {
    if (!mounted) return;
    final p = widget.product;
    await showShareOptionsSheet(
      context,
      data: ShareProductData(
        productId:          p.id,
        productName:        p.name,
        productPrice:       p.price.toStringAsFixed(2),
        currencySymbol:     p.currencySymbol,
        storeName:          p.sellerName,
        sellerLogo:         p.sellerLogo,
        imageUrls:          p.images
            .map((img) => ImageKitService.productFullUrl(img))
            .toList(),
        adText:             '', // لا يوجد نص من Gemini هنا — يُبنى تلقائياً
        productDescription: p.description,
        videoUrl:           sougaFirstVideoUrl(p.gallery),
        offerPercent:       p.isOfferLive ? p.offerPercent : 0,
        regularPrice:       p.regularPrice.toStringAsFixed(2),
        offerEndsAt:        p.dealEndsAt,
      ),
    );
  }

  // ── فتح موقع المتجر على الخريطة ───────────────────────────────────────────
  // ── فتح محادثة مع البائع ────────────────────────────────────────────────
  Future<void> _openChat() async {
    final me = context.read<AuthProvider>().currentUser;
    if (me == null || me.uid == 'guest') {
      _requireLogin();
      return;
    }
    // لا يراسل البائع نفسه
    if (me.uid == widget.product.sellerId) return;

    final product = widget.product;
    // ignore: use_build_context_synchronously
    final messenger = ScaffoldMessenger.of(context);

    try {
      final roomId = await ChatService.getOrCreateRoom(
        myUid:      me.uid,
        myName:     me.name,
        myImage:    me.profileImage,
        otherUid:   product.sellerId,
        otherName:  product.sellerName,
        otherImage: product.sellerLogo,
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            roomId:     roomId,
            otherName:  product.sellerName,
            otherImage: product.sellerLogo,
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('تعذر فتح المحادثة، حاول مجدداً')),
      );
    }
  }

  Future<void> _openStoreOnMap(String location) async {
    if (location.isEmpty) return;
    final clean = location.replaceAll(' ', '');
    final uri   = Uri.parse('https://maps.google.com/?q=$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      final parts  = clean.split(',');
      final lat    = parts[0];
      final lng    = parts.length > 1 ? parts[1] : '';
      final osmUri = Uri.parse(
          'https://www.openstreetmap.org/?mlat=$lat&mlon=$lng#map=15/$lat/$lng');
      await launchUrl(osmUri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user    = context.watch<AuthProvider>().currentUser;
    final isGuest = user == null || user.uid == 'guest';
    final uid     = user?.uid ?? 'guest';
    final cart    = context.watch<CartProvider>();
    final favs    = context.watch<FavoritesProvider>();
    // ✅ Variant-aware: يتحقق من السطر المطابق للتركيبة المختارة تحديداً
    // (أو المنتج التقليدي إن لم توجد متغيرات) بدل أي سطر لهذا المنتج.
    final inCart  = cart.isInCart(widget.product.id, variantId: _selectedVariant?.id);
    final colors  = context.colors;

    return Scaffold(
      backgroundColor: colors.background,
      body: CustomScrollView(slivers: [
        // ─── صور المنتج ──────────────────────────────────
        _ProductGalleryHeader(
          product: widget.product,
          controller: _galleryController,
          onSharePressed: _shareProduct,
          uid: uid,
          isGuest: isGuest,
          favs: favs,
          onRequireLogin: _requireLogin,
        ),

        // ✅ شريط المصغرات الجديد — Hero + الألوان + المقاسات فقط (بلا صور
        // Item العامة كما اشترطت)، بتزامن ثنائي الاتجاه كامل مع المعرض أعلاه.
        SliverToBoxAdapter(
          child: ProductGalleryThumbnailBar(controller: _galleryController),
        ),

        SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // ─── الاسم والسعر ─────────────────────────────
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(widget.product.name,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${formatMoney(_effectivePrice)} ${widget.product.currencySymbol}',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: colors.primary)),
                // ✅ السعر قبل الخصم + نسبة الخصم (للمنتجات بلا متغيرات فقط حتى لا
                // نقارن سعر خيار معيّن بسعر المنتج الأساسي)
                if (_displayOriginal > _effectivePrice) ...[
                  const SizedBox(height: 2),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${formatMoney(_displayOriginal)} ${widget.product.currencySymbol}',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textHint,
                          decoration: TextDecoration.lineThrough,
                        )),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: colors.error,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '-${(((_displayOriginal - _effectivePrice) / _displayOriginal) * 100).round()}%',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ]),
                ],
              ]),
            ]),
            // ✅ الوصف المختصر + حالة المنتج + القسم الفرعي المخصّص (تظهر فقط إن وُجدت)
            // ✅ العرض الخاص: بانر العدّاد (يختفي ويعود السعر العادي عند الانتهاء)
            if (widget.product.isOfferLive)
              OfferBanner(
                product: widget.product,
                regularUnit: _regularUnit,
                offerUnit: _effectivePrice,
                onExpired: () { if (mounted) setState(() {}); },
              ),
            _ProductQuickInfo(product: widget.product),
            const SizedBox(height: 12),

            // ─── اختيار المتغيرات (لون/مقاس/...) — تظهر شرطياً فقط عند
            // hasVariants==true، وتُحدِّث السعر/المخزون أعلاه فوراً حسب
            // التركيبة المختارة، وتُزامن معرض الصور عبر jumpToOption. ──
            PurchaseGuide(
              key: _optionsKey,
              active: _guideStep == _GuideStep.options,
              ring: GuideRing.optionsCircle,
              hint: 'اختر الخيارات أولاً',
              child: _VariantSelectorSection(
                product: widget.product,
                galleryController: _galleryController,
                onVariantResolved: _onVariantResolved,
                onUserSelected: _onUserSelected,
              ),
            ),

            // ─── بطاقة معلومات المتجر المحسّنة ──────────────
            _SellerInfoCard(
              product:       widget.product,
              onMapPressed:  _openStoreOnMap,
              // زر المراسلة يظهر فقط للمشتري، لا للبائع على منتجاته
              onChatPressed: (user != null &&
                              user.uid != 'guest' &&
                              user.uid != widget.product.sellerId)
                  ? _openChat
                  : null,
            ),
            const SizedBox(height: 12),

            // ─── تقييم + مخزون ────────────────────────────
            Row(children: [
              _RatingBadge(rating: widget.product.rating, count: widget.product.reviewCount),
              const Spacer(),
              _StockBadge(
                awaitingSelection: widget.product.hasVariants && _selectedVariant == null,
                hasStock: _effectiveStock > 0,
                stock: _effectiveStock,
              ),
            ]),
            const SizedBox(height: 12),

            // ─── أزرار الإعجاب والمشاركة ──────────────────
            _LikeShareRow(
              product: widget.product,
              uid: uid,
              isGuest: isGuest,
              favs: favs,
              onRequireLogin: _requireLogin,
              onShare: _shareProduct,
            ),
            const SizedBox(height: 16),

            // ✅ زر "اسأل سوجا" الذكي: يفتح محادثة سريعة عن هذا المنتج تحديداً
            _AskSougaButton(product: widget.product),
            const SizedBox(height: 16),

            const Divider(),
            const SizedBox(height: 12),

            // ─── الوصف ────────────────────────────────────
            _DescriptionSection(description: widget.product.description),
            const SizedBox(height: 20),

            // ✅ جديد — قسم المواصفات: شرطي بالكامل حسب product.attributes
            // (خصائص وصفية isVariant=false — مثال: الرام/المعالج/نوع القماش).
            // منتج قديم/بسيط بلا attributes لا يُبنى له هذا القسم إطلاقاً.
            _SpecificationsSection(attributes: widget.product.attributes),
            if (widget.product.attributes.isNotEmpty) const SizedBox(height: 20),

            // ─── الكمية ───────────────────────────────────
            _QuantitySelector(
              qty: _qty,
              maxStock: _effectiveStock,
              onChanged: (v) => setState(() => _qty = v),
            ),
            const SizedBox(height: 20),

            // ─── أزرار الشراء ─────────────────────────────
            // ✅ Variant-aware Cart: السطر يُخزَّن بمفتاح (productId,
            // variantId)، والسعر المخزَّن Snapshot ثابت وقت الإضافة
            // (سعر التركيبة المختارة إن وُجدت، وإلا سعر المنتج كالمعتاد).
            PurchaseGuide(
              key: _buyKey,
              // الخطوة 2 لا تظهر إن كانت التركيبة المختارة غير قابلة للشراء.
              active: _guideStep == _GuideStep.purchase && _canPurchase,
              ring: GuideRing.fit,
              hint: 'ممتاز! اختر: أضف إلى السلة أو اشترِ الآن',
              child: _PurchaseButtonsRow(
              // منتج متعدد الخيارات بلا اختيار صريح: الأزرار تبقى قابلة للنقر لتشغيل الإرشاد.
              canPurchase: _canPurchase || _needsChoice,
              inCart: inCart,
              onAddToCart: () {
                if (_needsChoice) { _guideToOptions(); return; }
                _setGuide(_GuideStep.none);
                cart.addItem(
                  widget.product, quantity: _qty,
                  variantId: _selectedVariant?.id,
                  variantOptionValues: _buildVariantLabelSnapshot(),
                  unitPriceOverride: _effectivePrice,
                  regularUnitPrice: _regularUnit,
                );
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: const Text('✅ تم إضافة المنتج للسلة'),
                  backgroundColor: colors.success));
              },
              onBuyNow: () {
                if (_needsChoice) { _guideToOptions(); return; }
                _setGuide(_GuideStep.none);
                cart.addItem(
                  widget.product, quantity: _qty,
                  variantId: _selectedVariant?.id,
                  variantOptionValues: _buildVariantLabelSnapshot(),
                  unitPriceOverride: _effectivePrice,
                  regularUnitPrice: _regularUnit,
                );
                // ✅ الشراء الآن → مباشرة لشاشة السلة بحركة انزلاق (الإرشاد يتابع لزر الإتمام)
                Navigator.of(context).push(PageRouteBuilder(
                  transitionDuration: const Duration(milliseconds: 420),
                  pageBuilder: (_, __, ___) => const CartScreen(),
                  transitionsBuilder: (_, anim, __, child) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, .12), end: Offset.zero)
                          .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
                      child: child)),
                ));
              },
            ),
            ),
          ])),

          Divider(thickness: 8, color: colors.divider),

          // ─── التقييمات (تعكس العدد الحي فور توفّر تقييمات جديدة) ────
          _ReviewsSection(product: widget.product, uid: uid, isGuest: isGuest, user: user),

          Divider(thickness: 8, color: colors.divider),

          // ─── منتجات مشابهة (نفس الفئة) ─────────────────────
          _SimilarProductsSection(product: widget.product),

          // ─── منتجات من نفس البائع ─────────────────────────
          Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text('منتجات من نفس البائع',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: colors.textPrimary))),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('products')
                .where('sellerId', isEqualTo: widget.product.sellerId).limit(6).snapshots(),
            builder: (ctx, snap) {
              if (!snap.hasData) return const SizedBox();
              final products = snap.data!.docs
                  .map((d) => ProductModel.fromMap(d.data() as Map<String, dynamic>, d.id))
                  .where((p) => p.id != widget.product.id).toList();
              if (products.isEmpty) return const SizedBox(height: 16);
              return SizedBox(height: 220, child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: products.length,
                itemBuilder: (_, i) => ProductCard(product: products[i],
                    onTap: () => Navigator.pushReplacement(ctx, MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(product: products[i])))),
              ));
            },
          ),
          const SizedBox(height: 24),
        ])),
      ]),
    );
  }
}

// ── بطاقة معلومات المتجر المحسّنة ──────────────────────────────────────────────
// تعرض: شعار المتجر الكبير + اسمه + وصفه + زر الخريطة (إن توفر الموقع)
class _SellerInfoCard extends StatelessWidget {
  final ProductModel product;
  final void Function(String location) onMapPressed;
  final VoidCallback? onChatPressed;

  const _SellerInfoCard({
    required this.product,
    required this.onMapPressed,
    this.onChatPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.primary.withValues(alpha: 0.15)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        // ── شعار المتجر الكبير ──────────────────────────────────────────────
        Container(
          width: 52, height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: colors.border,
            boxShadow: [
              BoxShadow(
                color:      Colors.black.withValues(alpha: 0.08),
                blurRadius: 6,
                offset:     const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: product.sellerLogo.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl:    ImageKitService.avatarUrl(product.sellerLogo),
                  fit:         BoxFit.cover,
                  placeholder: (_, __) => const _StorePlaceholder(),
                  errorWidget: (_, __, ___) => const _StorePlaceholder(),
                )
              : const _StorePlaceholder(),
          ),
        ),
        const SizedBox(width: 12),

        // ── اسم المتجر + وصفه ──────────────────────────────────────────────
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            product.sellerName,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize:   14,
              color:      colors.textPrimary,
            ),
          ),
          if (product.storeDescription.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              product.storeDescription,
              maxLines:  2,
              overflow:  TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color:    colors.textSecondary,
                height:   1.4,
              ),
            ),
          ],
        ])),

        // ── أزرار: مراسلة + خريطة ─────────────────────────────────────────
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (onChatPressed != null)
            Tooltip(
              message: 'مراسلة البائع',
              child: InkWell(
                onTap: onChatPressed,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.chat_outlined,
                      color: colors.primary, size: 22),
                ),
              ),
            ),
          const SizedBox(width: 6),
          _MapButton(sellerId: product.sellerId, onMapPressed: onMapPressed),
        ]),
      ]),
    );
  }
}

// ── أيقونة placeholder للمتجر ──────────────────────────────────────────────────
class _StorePlaceholder extends StatelessWidget {
  const _StorePlaceholder();
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      color: colors.primary.withValues(alpha: 0.08),
      child: Icon(Icons.store_rounded, color: colors.primary, size: 28),
    );
  }
}

// ── زر الخريطة — يجلب storeLocation من Firestore بـ sellerId ──────────────────
class _MapButton extends StatelessWidget {
  final String sellerId;
  final void Function(String location) onMapPressed;

  const _MapButton({required this.sellerId, required this.onMapPressed});

  @override
  Widget build(BuildContext context) {
    if (sellerId.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(sellerId)
          .snapshots(),
      builder: (_, snap) {
        final data     = snap.data?.data() as Map<String, dynamic>?;
        final location = (data?['storeLocation'] ?? '').toString().trim();

        if (location.isEmpty) return const SizedBox.shrink();

        return Tooltip(
          message: 'موقع المتجر على الخريطة',
          child: InkWell(
            onTap: () => onMapPressed(location),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color:        colors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.location_on_rounded,
                color: colors.primary,
                size: 22,
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─── قسم التقييمات ────────────────────────────────────────────────────────────
// ✅ مُعاد هيكلته: كل شيء (شارة التقييم في الهيدر، بطاقة ملخص Souga AI،
// وقائمة التقييمات) الآن مبني داخل نفس StreamBuilder الحي — بمجرد كتابة
// التقييمات التمهيدية (أو أي تقييم حقيقي جديد) في Firestore، يتحدّث العدد
// والمتوسط والبطاقات فوراً دون الحاجة لإعادة فتح الصفحة.
class _ReviewsSection extends StatefulWidget {
  final ProductModel product;
  final String uid;
  final bool isGuest;
  final dynamic user;
  const _ReviewsSection({required this.product, required this.uid, required this.isGuest, this.user});

  @override
  State<_ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<_ReviewsSection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return StreamBuilder<List<ReviewModel>>(
      stream: ReviewsService.getProductReviews(widget.product.id),
      builder: (context, snap) {
        final hasLiveData = snap.hasData;
        final reviews      = snap.data ?? const <ReviewModel>[];

        // ✅ القيم الحية من التيار عند توفّرها، وإلا القيم الأصلية من المنتج
        // (تفادياً لوميض "0 تقييم" قبل وصول أول دفعة من Firestore).
        final liveCount = hasLiveData ? reviews.length : widget.product.reviewCount;
        final liveRating = reviews.isNotEmpty
            ? reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length
            : widget.product.rating;

        final shown = _showAll ? reviews : reviews.take(3).toList();

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Row(children: [
            const Text('التقييمات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            _RatingBadge(rating: liveRating, count: liveCount),
            const Spacer(),
            if (!widget.isGuest)
              TextButton.icon(
                icon: const Icon(Icons.rate_review_outlined, size: 16),
                label: const Text('أضف تقييم', style: TextStyle(fontSize: 13)),
                onPressed: () => _showReviewDialog(context),
              ),
          ])),

          // ✅ بطاقة "ملخص Souga AI" — تُقاس بالعدد الحي، فتظهر فور اكتمال
          // التقييمات التمهيدية بدون الحاجة لإعادة فتح الصفحة.
          if (liveCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: _AiReviewSummaryCard(
                productId:   widget.product.id,
                reviewCount: liveCount,
              ),
            ),

          if (!hasLiveData)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (reviews.isEmpty)
            Padding(padding: const EdgeInsets.all(16),
                child: Text('لا توجد تقييمات بعد. كن أول من يُقيّم!',
                    style: TextStyle(color: colors.textSecondary)))
          else
            Column(children: [
              ...shown.map((r) => _ReviewCard(review: r, uid: widget.uid, productId: widget.product.id)),
              if (reviews.length > 3 && !_showAll)
                TextButton(
                  onPressed: () => setState(() => _showAll = true),
                  child: Text('عرض كل التقييمات (${reviews.length})',
                      style: TextStyle(color: colors.primary)),
                ),
            ]),
        ]);
      },
    );
  }

  void _showReviewDialog(BuildContext context) async {
    double selectedRating = 5.0;
    final commentCtrl = TextEditingController();
    bool isSubmitting = false;

    final existing = await ReviewsService.getUserReview(widget.product.id, widget.uid);
    if (existing != null) {
      selectedRating = existing.rating;
      commentCtrl.text = existing.comment;
    }

    if (!context.mounted) return;
    final colors = context.colors;

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 24, right: 24, top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(existing != null ? 'تعديل تقييمك' : 'إضافة تقييم',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            const Text('تقييمك:', style: TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            Row(children: List.generate(5, (i) {
              final star = i + 1.0;
              return GestureDetector(
                onTap: () => setModalState(() => selectedRating = star),
                child: Padding(padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    star <= selectedRating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: colors.accent, size: 36,
                  )),
              );
            })),
            const SizedBox(height: 16),
            TextField(
              controller: commentCtrl, maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'اكتب تعليقك هنا...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: isSubmitting ? null : () async {
                setModalState(() => isSubmitting = true);
                final result = await ReviewsService.submitReview(
                  productId: widget.product.id,
                  userId: widget.uid,
                  userName: widget.user?.name ?? 'مستخدم',
                  userImage: widget.user?.profileImage ?? '',
                  rating: selectedRating,
                  comment: commentCtrl.text.trim(),
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(result == 'success'
                      ? '✅ تم حفظ تقييمك'
                      : result == 'denied'
                          ? 'يمكنك تقييم المنتج بعد استلامه واكتمال طلبك.'
                          : '❌ حدث خطأ'),
                  backgroundColor: result == 'success' ? colors.success : colors.error,
                ));
              },
              child: isSubmitting
                  ? const SizedBox(height: 22, width: 22,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(existing != null ? 'تحديث التقييم' : 'إرسال التقييم'),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─── بطاقة تقييم ───────────────────────────────────────────────────────────────
class _ReviewCard extends StatelessWidget {
  final ReviewModel review;
  final String uid;
  final String productId;
  const _ReviewCard({required this.review, required this.uid, required this.productId});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isOwner = review.userId == uid;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: colors.primary.withValues(alpha: 0.1),
            backgroundImage: review.userImage.isNotEmpty ? NetworkImage(review.userImage) : null,
            child: review.userImage.isEmpty
                ? Text(review.userName.isNotEmpty ? review.userName[0] : 'م',
                    style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold))
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(review.userName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Row(children: List.generate(5, (i) => Icon(
              i < review.rating ? Icons.star_rounded : Icons.star_outline_rounded,
              color: colors.accent, size: 14,
            ))),
          ])),
          if (isOwner)
            IconButton(
              icon: Icon(Icons.delete_outline, size: 18, color: colors.error),
              onPressed: () async {
                final confirm = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
                  title: const Text('حذف التقييم'),
                  content: const Text('هل تريد حذف تقييمك؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
                    TextButton(onPressed: () => Navigator.pop(context, true),
                        child: Text('حذف', style: TextStyle(color: colors.error))),
                  ],
                ));
                if (confirm == true) {
                  await ReviewsService.deleteReview(review.id, productId);
                }
              },
            ),
        ]),
        if (review.comment.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(review.comment,
              style: TextStyle(fontSize: 13, color: colors.textSecondary, height: 1.5)),
        ],
      ]),
    );
  }
}

// ─── شارة التقييم ──────────────────────────────────────────────────────────────
class _RatingBadge extends StatelessWidget {
  final double rating;
  final int count;
  const _RatingBadge({required this.rating, required this.count});

  @override
  Widget build(BuildContext context) {
    if (rating == 0) return const SizedBox();
    final colors = context.colors;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.star_rounded, size: 15, color: colors.accent),
      const SizedBox(width: 2),
      Text(rating.toStringAsFixed(1),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
      if (count > 0) ...[
        const SizedBox(width: 2),
        Text('($count)', style: TextStyle(fontSize: 11, color: colors.textSecondary)),
      ],
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  ✅ "اسأل سوجا": زر + محادثة ذكية عن المنتج المعروض تحديداً
// ═══════════════════════════════════════════════════════════════════════════

// ── الزر البارز فوق قسم الوصف ──────────────────────────────────────────────
class _AskSougaButton extends StatelessWidget {
  final ProductModel product;
  const _AskSougaButton({required this.product});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _AskSougaSheet(product: product),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.primary, colors.primaryDark],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color:      colors.primary.withValues(alpha: 0.28),
              blurRadius: 14,
              offset:     const Offset(0, 5),
            ),
          ],
        ),
        child: Row(children: [
          Container(
            width: 42, height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('اسأل سوجا عن هذا المنتج',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 2),
            Text('إجابات ذكية فورية بناءً على تفاصيل المنتج',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11)),
          ])),
          const Icon(Icons.chevron_left_rounded, color: Colors.white70),
        ]),
      ),
    );
  }
}

// ── رسالة واحدة داخل المحادثة ────────────────────────────────────────────────
class _AskMessage {
  final bool isUser;
  final String text;
  final bool isLoading;
  final bool isError;
  const _AskMessage({
    required this.isUser,
    required this.text,
    this.isLoading = false,
    this.isError = false,
  });
}

// ── نافذة المحادثة السفلية ────────────────────────────────────────────────
class _AskSougaSheet extends StatefulWidget {
  final ProductModel product;
  const _AskSougaSheet({required this.product});

  @override
  State<_AskSougaSheet> createState() => _AskSougaSheetState();
}

class _AskSougaSheetState extends State<_AskSougaSheet> {
  final _questionCtrl = TextEditingController();
  final _scrollCtrl   = ScrollController();
  final List<_AskMessage> _messages = [];
  bool _isSending = false;

  static const List<String> _suggestedQuestions = [
    'هل يناسبني؟',
    'هل السعر مناسب؟',
    'بم أقارنه؟',
    'ما أبرز مميزاته؟',
    'ما عيوبه المحتملة؟',
    'كيف أستخدمه وأعتني به؟',
  ];

  @override
  void dispose() {
    _questionCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? presetQuestion]) async {
    final question = (presetQuestion ?? _questionCtrl.text).trim();
    if (question.isEmpty || _isSending) return;

    setState(() {
      _messages.add(_AskMessage(isUser: true, text: question));
      _messages.add(const _AskMessage(isUser: false, text: '', isLoading: true));
      _isSending = true;
      _questionCtrl.clear();
    });
    _scrollToBottom();

    final p = widget.product;
    // سجل المحادثة (بدون رسالة التحميل ولا السؤال الحالي ولا الأخطاء)
    final hist = <Map<String, String>>[
      for (final m in _messages.take(_messages.length - 2))
        if (!m.isLoading && !m.isError && m.text.trim().isNotEmpty)
          {'role': m.isUser ? 'user' : 'assistant', 'text': m.text},
    ];
    final result = await AiAssistantService.askProduct(
      productId:          p.id,
      productName:        p.name,
      productDescription: p.description,
      productPrice:       p.price.toStringAsFixed(2),
      currencySymbol:     p.currencySymbol,
      category:           p.category,
      rating:             p.rating,
      reviewCount:        p.reviewCount,
      sellerName:         p.sellerName,
      question:           question,
      condition:          p.condition,
      stock:              p.stock,
      shippingFee:        p.shippingFee,
      attributes:         p.attributes,
      history:            hist,
    );

    if (!mounted) return;
    setState(() {
      if (_messages.isNotEmpty && _messages.last.isLoading) {
        _messages.removeLast();
      }
      _messages.add(_AskMessage(
        isUser:  false,
        text:    result.isSuccess ? result.answer! : (result.errorMessage ?? 'حدث خطأ غير متوقع'),
        isError: !result.isSuccess,
      ));
      _isSending = false;
    });
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final p = widget.product;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, sc) => Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(children: [
            // شريط السحب
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: colors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),

            // هيدر
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(gradient: colors.primaryGradient, shape: BoxShape.circle),
                  child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('اسأل سوجا',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: colors.textSecondary)),
                ])),
                IconButton(
                  icon: Icon(Icons.close, color: colors.textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
            ),
            Divider(height: 1, color: colors.divider),

            // المحادثة
            Expanded(
              child: _messages.isEmpty
                  ? _buildEmptyState(colors)
                  : ListView.builder(
                      controller: sc,
                      padding: const EdgeInsets.all(14),
                      itemCount: _messages.length,
                      itemBuilder: (_, i) => _buildBubble(_messages[i], colors),
                    ),
            ),

            // أسئلة مقترحة — تظهر فقط قبل أول سؤال لتفادي التشويش لاحقاً
            if (_messages.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Wrap(
                  spacing: 8, runSpacing: 8,
                  children: _suggestedQuestions.map((q) => ActionChip(
                    label: Text(q, style: const TextStyle(fontSize: 12)),
                    backgroundColor: colors.primary.withValues(alpha: 0.08),
                    side: BorderSide(color: colors.primary.withValues(alpha: 0.25)),
                    onPressed: _isSending ? null : () => _send(q),
                  )).toList(),
                ),
              ),

            // حقل الإدخال
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _questionCtrl,
                      minLines: 1, maxLines: 3,
                      textDirection: TextDirection.rtl,
                      enabled: !_isSending,
                      decoration: InputDecoration(
                        hintText: 'اكتب سؤالك عن المنتج...',
                        filled: true, fillColor: colors.background,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _isSending ? null : () => _send(),
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: _isSending ? colors.textHint : colors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: _isSending
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildEmptyState(SougaColors colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.chat_bubble_outline_rounded, size: 46, color: colors.textHint),
          const SizedBox(height: 12),
          Text(
            'اسأل أي سؤال عن هذا المنتج، وسيجيبك سوجا فوراً بناءً على تفاصيله الفعلية.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: colors.textSecondary, height: 1.6),
          ),
        ]),
      ),
    );
  }

  Widget _buildBubble(_AskMessage msg, SougaColors colors) {
    final isUser = msg.isUser;
    return Align(
      alignment: isUser ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isUser
              ? colors.primary
              : (msg.isError ? colors.error.withValues(alpha: 0.1) : colors.background),
          borderRadius: BorderRadius.only(
            topLeft:     const Radius.circular(16),
            topRight:    const Radius.circular(16),
            bottomLeft:  Radius.circular(isUser ? 4 : 16),
            bottomRight: Radius.circular(isUser ? 16 : 4),
          ),
          border: !isUser
              ? Border.all(color: msg.isError ? colors.error.withValues(alpha: 0.3) : colors.border)
              : null,
        ),
        child: msg.isLoading
            ? SizedBox(width: 34, height: 18, child: _TypingDots(color: colors.textSecondary))
            : Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isUser) ...[
                    Icon(msg.isError ? Icons.error_outline : Icons.auto_awesome_rounded,
                        size: 14, color: msg.isError ? colors.error : colors.primary),
                    const SizedBox(width: 6),
                  ],
                  Flexible(child: Text(msg.text,
                      style: TextStyle(
                        fontSize: 13, height: 1.6,
                        color: isUser ? Colors.white : (msg.isError ? colors.error : colors.textPrimary),
                      ))),
                ],
              ),
      ),
    );
  }
}

// ── مؤشر "يكتب الآن..." — ثلاث نقاط متحركة بدون أي حزمة خارجية ─────────────
class _TypingDots extends StatefulWidget {
  final Color color;
  const _TypingDots({required this.color});

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))
      ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final t = (_ctrl.value + i * 0.2) % 1.0;
            final opacity = (0.3 + 0.7 * (1 - (t - 0.5).abs() * 2)).clamp(0.3, 1.0);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Opacity(
                opacity: opacity,
                child: Container(
                  width: 6, height: 6,
                  decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  ✅ بطاقة "ملخص Souga AI"
// ═══════════════════════════════════════════════════════════════════════════
class _AiReviewSummaryCard extends StatefulWidget {
  final String productId;
  final int reviewCount;
  const _AiReviewSummaryCard({required this.productId, required this.reviewCount});

  @override
  State<_AiReviewSummaryCard> createState() => _AiReviewSummaryCardState();
}

class _AiReviewSummaryCardState extends State<_AiReviewSummaryCard> {
  ReviewSummaryResult? _result;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _AiReviewSummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reviewCount != widget.reviewCount) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final result = await AiAssistantService.summarizeReviews(productId: widget.productId);
    if (!mounted) return;
    setState(() {
      _result  = result;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (_loading) {
      return _buildLoadingCard(colors);
    }

    final result = _result;
    if (result == null || !result.isSuccess) {
      return const SizedBox.shrink();
    }

    final s = result.summary!;
    final percentColor = s.satisfactionPercent >= 70
        ? colors.success
        : (s.satisfactionPercent >= 40 ? colors.warning : colors.error);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary.withValues(alpha: 0.15)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(gradient: colors.primaryGradient, shape: BoxShape.circle),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 15),
          ),
          const SizedBox(width: 8),
          Text('ملخص Souga AI',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: colors.textPrimary)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: percentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.favorite_rounded, size: 12, color: percentColor),
              const SizedBox(width: 4),
              Text('${s.satisfactionPercent}% رضا',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: percentColor)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),

        if (s.summary.isNotEmpty)
          Text(s.summary,
              style: TextStyle(fontSize: 13, color: colors.textSecondary, height: 1.6)),

        if (s.positives.isNotEmpty || s.negatives.isNotEmpty) ...[
          const SizedBox(height: 12),
          if (s.positives.isNotEmpty)
            _SummaryPointsList(
              icon: Icons.thumb_up_rounded,
              color: colors.success,
              points: s.positives,
            ),
          if (s.positives.isNotEmpty && s.negatives.isNotEmpty)
            const SizedBox(height: 8),
          if (s.negatives.isNotEmpty)
            _SummaryPointsList(
              icon: Icons.thumb_down_rounded,
              color: colors.error,
              points: s.negatives,
            ),
        ],

        const SizedBox(height: 8),
        Text('تحليل تلقائي من تقييمات المستخدمين الفعلية',
            style: TextStyle(fontSize: 10, color: colors.textHint)),
      ]),
    );
  }

  Widget _buildLoadingCard(SougaColors colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Row(children: [
        SizedBox(
          width: 18, height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: colors.primary),
        ),
        const SizedBox(width: 10),
        Text('سوجا يحلّل التقييمات...',
            style: TextStyle(fontSize: 12.5, color: colors.textSecondary)),
      ]),
    );
  }
}

// ── قائمة نقاط مصغّرة (إيجابيات/سلبيات) داخل بطاقة الملخص ─────────────────────
class _SummaryPointsList extends StatelessWidget {
  final IconData icon;
  final Color color;
  final List<String> points;
  const _SummaryPointsList({required this.icon, required this.color, required this.points});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: points.map((point) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(point,
              style: TextStyle(fontSize: 12.5, color: context.colors.textPrimary, height: 1.4))),
        ]),
      )).toList(),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  ✅ Variant Selector — Universal Product Engine
//
//  يُبنى فوق VariantRepository و product.optionSets/variantKeys. يظهر
//  شرطياً فقط عند hasVariants==true (منتج بلا متغيرات لا يعرض أي شيء هنا
//  — Fallback كامل للمنتجات القديمة والبسيطة). كل اختيار قيمة:
//    1) يُحدِّث الحالة المحلية (أي قيمة مختارة لكل خاصية).
//    2) يُزامن معرض الصور عبر galleryController.jumpToOption (لون/مقاس).
//    3) يُطابق التركيبة الكاملة مقابل قائمة variants الحية من Firestore،
//       ويُبلّغ الشاشة الأب بالتركيبة المطابقة (أو null) لتحديث
//       السعر/المخزون/إمكانية الشراء المعروضة أعلى الصفحة.
// ═══════════════════════════════════════════════════════════════════════════
class _VariantSelectorSection extends StatefulWidget {
  final ProductModel product;
  final ProductGalleryController galleryController;
  final ValueChanged<ProductVariantModel?> onVariantResolved;
  /// يُستدعى فقط عند اختيار المستخدم الفعلي (لا عند الاختيار الافتراضي المسبق).
  final VoidCallback? onUserSelected;

  const _VariantSelectorSection({
    required this.product,
    required this.galleryController,
    required this.onVariantResolved,
    this.onUserSelected,
  });

  @override
  State<_VariantSelectorSection> createState() => _VariantSelectorSectionState();
}

class _VariantSelectorSectionState extends State<_VariantSelectorSection> {
  final VariantRepository _variantRepo = VariantRepository();
  // key الخاصية (مثال 'color') → valueId المختار حالياً (مثال 'red')
  final Map<String, String> _selected = {};

  @override
  void initState() {
    super.initState();
    // ✅ بلا اختيار افتراضي (كما في المتاجر العالمية): المشتري يختار بنفسه، فيظهر
    // «اختر الخيارات» ويستمر الإرشاد حتى يكتمل الاختيار. الاستثناء: خاصية لها
    // قيمة واحدة فقط لا خيار فيها فتُحدَّد تلقائياً.
    for (final key in widget.product.variantKeys) {
      final values = widget.product.optionSets[key] ?? const [];
      if (values.length == 1) _selected[key] = values.first.valueId;
    }
  }

  void _select(String key, String valueId) {
    if (_selected[key] == valueId) return;
    setState(() => _selected[key] = valueId);
    widget.galleryController.jumpToOption(key, valueId);
    // يُبلَّغ الأب فقط عند اكتمال اختيار كل الخصائص (لينتقل الإرشاد للشراء).
    if (_selected.length == widget.product.variantKeys.length) widget.onUserSelected?.call();
  }

  ProductVariantModel? _matchVariant(List<ProductVariantModel> variants) {
    if (_selected.length != widget.product.variantKeys.length) return null;
    for (final v in variants) {
      final isMatch = widget.product.variantKeys.every((k) => v.optionValues[k] == _selected[k]);
      if (isMatch) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Fallback كامل: منتج بلا متغيرات (كل المنتجات القديمة/البسيطة)
    // لا يُبنى له أي StreamBuilder أو استعلام إضافي — يُعيد SizedBox فارغاً فوراً.
    if (!widget.product.hasVariants || widget.product.variantKeys.isEmpty) {
      return const SizedBox.shrink();
    }
    final colors = context.colors;

    return StreamBuilder<List<ProductVariantModel>>(
      stream: _variantRepo.watchAll(widget.product.id),
      builder: (context, snap) {
        final variants = snap.data ?? const <ProductVariantModel>[];
        final resolved = _matchVariant(variants);
        final isLoading = snap.connectionState == ConnectionState.waiting && !snap.hasData;

        // ✅ إبلاغ الشاشة الأب بعد انتهاء هذا الإطار (تفادي استدعاء
        // setState في شاشة أخرى أثناء بناء هذا الـ widget نفسه).
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onVariantResolved(resolved);
        });

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final key in widget.product.variantKeys) ...[
                _buildOptionRow(context, key),
                const SizedBox(height: 14),
              ],
              if (isLoading)
                Text('جاري تحميل الخيارات...',
                    style: TextStyle(fontSize: 12, color: colors.textHint))
              else if (_selected.length == widget.product.variantKeys.length && resolved == null)
                Row(children: [
                  Icon(Icons.info_outline, size: 14, color: colors.error),
                  const SizedBox(width: 6),
                  Expanded(child: Text('هذه التركيبة غير متوفرة حالياً',
                      style: TextStyle(fontSize: 12, color: colors.error))),
                ]),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOptionRow(BuildContext context, String key) {
    final colors = context.colors;
    final values = widget.product.optionSets[key] ?? const [];
    if (values.isEmpty) return const SizedBox.shrink();
    // ✅ أي خاصية قيمها ذات لون (hex) تُعرَض بعينات لونية، لا خاصية 'color' فقط
    // (تشمل خاصية ألوان أضافها البائع باسم مخصّص مثل "لون الغطاء").
    final isColor = key == 'color' || values.any((v) => (v.hex ?? '').isNotEmpty);
    final selectedId = _selected[key];
    final selectedLabel = values
        .where((v) => v.valueId == selectedId)
        .map((v) => v.label)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Text('${attributeDisplayLabel(key)}:',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          if (selectedLabel.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(selectedLabel.first, style: TextStyle(fontSize: 13, color: colors.textSecondary)),
          ],
        ]),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8, runSpacing: 8,
          children: values.map((v) {
            final isSelected = selectedId == v.valueId;
            return isColor
                ? _ColorSwatchChip(
                    value: v, isSelected: isSelected,
                    onTap: v.isAvailable ? () => _select(key, v.valueId) : null,
                  )
                : _TextOptionChip(
                    value: v, isSelected: isSelected,
                    onTap: v.isAvailable ? () => _select(key, v.valueId) : null,
                  );
          }).toList(),
        ),
      ],
    );
  }
}

// ── شريحة اختيار لونية (دائرة بلون الـ hex) ────────────────────────────────
class _ColorSwatchChip extends StatelessWidget {
  final ProductOptionValueRef value;
  final bool isSelected;
  final VoidCallback? onTap;
  const _ColorSwatchChip({required this.value, required this.isSelected, this.onTap});

  Color _parseHex(String? hex) {
    if (hex == null || hex.isEmpty) return Colors.grey;
    final clean = hex.replaceAll('#', '');
    final parsed = int.tryParse('FF$clean', radix: 16);
    return parsed != null ? Color(parsed) : Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final swatchColor = _parseHex(value.hex);
    final unavailable = !value.isAvailable;

    return Opacity(
      opacity: unavailable ? 0.35 : 1.0,
      child: Tooltip(
        message: unavailable ? '${value.label} (غير متوفر)' : value.label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: swatchColor,
              border: Border.all(
                color: isSelected ? colors.primary : colors.border,
                width: isSelected ? 2.5 : 1,
              ),
              boxShadow: isSelected
                  ? [BoxShadow(color: colors.primary.withValues(alpha: 0.3), blurRadius: 6)]
                  : null,
            ),
            child: unavailable
                ? const Center(child: Icon(Icons.close_rounded, size: 16, color: Colors.black45))
                : (isSelected
                    ? Icon(Icons.check_rounded, size: 18,
                        color: swatchColor.computeLuminance() > 0.5 ? Colors.black87 : Colors.white)
                    : null),
          ),
        ),
      ),
    );
  }
}

// ── شريحة اختيار نصية (مقاس/رام/تخزين/...) ─────────────────────────────────
class _TextOptionChip extends StatelessWidget {
  final ProductOptionValueRef value;
  final bool isSelected;
  final VoidCallback? onTap;
  const _TextOptionChip({required this.value, required this.isSelected, this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final unavailable = !value.isAvailable;

    return Opacity(
      opacity: unavailable ? 0.4 : 1.0,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? colors.primary.withValues(alpha: 0.1) : colors.surface,
            borderRadius: BorderRadius.circular(10),
            // عرض الحد ثابت (1.6) حتى لا يتغيّر عرض الشريحة عند الاختيار فتقفز
            // الشرائح بين الأسطر (ظهر في الفيديو: «5 سنة» تنزل للسطر التالي).
            border: Border.all(
              color: isSelected ? colors.primary : colors.border,
              width: 1.6,
            ),
          ),
          child: Text(
            unavailable ? '${value.label} ✕' : value.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600, // ثابت: تغيّر الوزن كان يوسّع الشريحة
              color: unavailable
                  ? colors.textHint
                  : (isSelected ? colors.primary : colors.textPrimary),
              decoration: unavailable ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  ✅ اسم عرض عربي موحّد لمفتاح خاصية (يُستخدم في Variant Selector وقسم
//  المواصفات معاً — مصدر واحد بدل تكرار نفس الخريطة في مكانين).
// ═══════════════════════════════════════════════════════════════════════════
String attributeDisplayLabel(String key) {
  switch (key) {
    case 'color': return 'اللون';
    case 'size': return 'المقاس';
    case 'ram': return 'الرام';
    case 'storage': return 'التخزين';
    case 'material': return 'نوع القماش';
    case 'processor': return 'المعالج';
    case 'battery': return 'البطارية';
    default: return key;
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  ✅ تفكيك أقسام الشاشة — Widgets مستقلة (المرحلة الأخيرة من Universal
//  Product Engine لهذه الشاشة). كل قسم أصبح الآن Stateless Widget بمعاملات
//  صريحة، بلا أي وصول مباشر لحالة الشاشة الأب — يسهّل الاختبار وإعادة
//  الاستخدام (مثال: _QuantitySelector/_PurchaseButtonsRow قابلان للاستخدام
//  مباشرة في أي شاشة تسوّق أخرى مستقبلاً).
// ═══════════════════════════════════════════════════════════════════════════

// ── هيدر المعرض (SliverAppBar + زر مشاركة + زر مفضلة + مؤشر صفحات) ────────
// ✅ تحسينات: الصورة تبدأ تحت شريط حالة الهاتف (شريط بلون الهوية خلفه) فلا
// تتداخل أيقونات الحالة معها، وأزرار (رجوع/مشاركة/مفضلة) داخل دوائر داكنة شبه
// شفافة لتبقى ظاهرة فوق الصور الفاتحة، ومؤشر الصفحات داخل كبسولة داكنة
// (وعدّاد «3 / 11» عند كثرة الصور بدل صف نقاط مزدحم).
class _GlassIconButton extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final String tooltip;
  final VoidCallback onPressed;
  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      child: Material(
        color: Colors.black.withValues(alpha: 0.38),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Tooltip(
            message: tooltip,
            child: SizedBox(
              width: 40, height: 40,
              child: Icon(icon, size: 22, color: color ?? Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductGalleryHeader extends StatelessWidget {
  final ProductModel product;
  final ProductGalleryController controller;
  final VoidCallback onSharePressed;
  final String uid;
  final bool isGuest;
  final FavoritesProvider favs;
  final VoidCallback onRequireLogin;

  const _ProductGalleryHeader({
    required this.product,
    required this.controller,
    required this.onSharePressed,
    required this.uid,
    required this.isGuest,
    required this.favs,
    required this.onRequireLogin,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final topInset = MediaQuery.of(context).padding.top;
    return SliverAppBar(
      expandedHeight: 380, pinned: true, backgroundColor: Theme.of(context).appBarTheme.backgroundColor ?? colors.primary,
      leading: _GlassIconButton(
        icon: Icons.arrow_back,
        tooltip: 'رجوع',
        onPressed: () => Navigator.maybePop(context),
      ),
      actions: [
        _GlassIconButton(
          icon: Icons.share_outlined,
          tooltip: 'مشاركة المنتج',
          onPressed: onSharePressed,
        ),
        StreamBuilder<bool>(
          stream: favs.isFavoriteStream(uid, product.id),
          builder: (_, snap) {
            final isFav = snap.data ?? false;
            return _GlassIconButton(
              icon: isFav ? Icons.favorite : Icons.favorite_outline,
              color: isFav ? Colors.redAccent : Colors.white,
              tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
              onPressed: () {
                favs.toggleFavorite(
                  uid: uid, productId: product.id,
                  productName: product.name, productImage: product.firstImage,
                );
              },
            );
          },
        ),
        const SizedBox(width: 4),
      ],
      flexibleSpace: FlexibleSpaceBar(
        // ✅ محرك المعرض: يعمل مع صورة واحدة أو فيديو+صور+ألوان+مقاسات.
        background: GestureDetector(
          // الضغط المطوّل يفتح رابط المنتج بالمتصفح (للمشاركة/النسخ).
          onLongPress: () {
            final url = 'https://souga-5fdb3.web.app/product/${product.id}';
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
          },
          child: Padding(
            // مسافة علوية بقدر شريط الحالة: الصورة لا تدخل تحته.
            padding: EdgeInsets.only(top: topInset),
            child: Stack(children: [
              Positioned.fill(
                child: ProductGalleryView(controller: controller, height: double.infinity),
              ),
              // تدرّج علوي خفيف خلف الأزرار
              Positioned(
                top: 0, left: 0, right: 0, height: 80,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter, end: Alignment.bottomCenter,
                        colors: [Colors.black.withValues(alpha: 0.28), Colors.transparent],
                      ),
                    ),
                  ),
                ),
              ),
              _GalleryIndicator(controller: controller),
            ]),
          ),
        ),
      ),
    );
  }
}

// مؤشر صفحات المعرض: نقاط داخل كبسولة داكنة، أو عدّاد عند كثرة الصور
class _GalleryIndicator extends StatelessWidget {
  final ProductGalleryController controller;
  const _GalleryIndicator({required this.controller});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final total = controller.gallery.length;
        if (total <= 1) return const SizedBox.shrink();
        final current = controller.currentPage.clamp(0, total - 1);
        final Widget content;
        if (total > 7) {
          content = Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.photo_library_outlined, size: 14, color: Colors.white),
            const SizedBox(width: 6),
            Text('${current + 1} / $total',
                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ]);
        } else {
          content = Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(total, (i) {
              final active = i == current;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: active ? 20 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: active ? colors.accent : Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          );
        }
        return Positioned(
          bottom: 12,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.42),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: content,
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── شارة "متوفر (كمية) / غير متوفر / اختر الخيارات" ────────────────────────
class _StockBadge extends StatelessWidget {
  final bool awaitingSelection;
  final bool hasStock;
  final int stock;
  const _StockBadge({required this.awaitingSelection, required this.hasStock, required this.stock});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // ✅ لمنتج بمتغيرات: قبل اكتمال الاختيار لا نعرف التوفر بعد، فنعرض
    // دعوة لاختيار الخيارات بدل "غير متوفر" المُضلِّلة.
    final label = awaitingSelection
        ? 'اختر الخيارات لعرض التوفر'
        : (hasStock
            ? (stock <= 5 ? '🔥 متبقي $stock فقط' : 'متوفر ($stock)')
            : 'غير متوفر');
    final color = awaitingSelection
        ? colors.textSecondary
        : (hasStock
            ? (stock <= 5 ? const Color(0xFFEF6C00) : colors.success)
            : colors.error);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(fontSize: 12, color: color)),
    );
  }
}

// ── صف الإعجاب + الحفظ + المشاركة ───────────────────────────────────────────
class _LikeShareRow extends StatelessWidget {
  final ProductModel product;
  final String uid;
  final bool isGuest;
  final FavoritesProvider favs;
  final VoidCallback onRequireLogin;
  final VoidCallback onShare;

  const _LikeShareRow({
    required this.product,
    required this.uid,
    required this.isGuest,
    required this.favs,
    required this.onRequireLogin,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(children: [
      StreamBuilder<int>(
        stream: favs.likesCountStream(product.id),
        builder: (_, snap) {
          final count = snap.data ?? 0;
          return StreamBuilder<bool>(
            stream: favs.isLikedStream(uid, product.id),
            builder: (_, likeSnap) {
              final liked = likeSnap.data ?? false;
              return GestureDetector(
                onTap: () {
                  if (isGuest) { onRequireLogin(); return; }
                  favs.toggleLike(uid: uid, productId: product.id);
                },
                child: Row(children: [
                  Icon(liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                      color: liked ? colors.primary : colors.textSecondary, size: 20),
                  const SizedBox(width: 4),
                  Text('$count', style: TextStyle(fontSize: 13, color: colors.textSecondary)),
                ]),
              );
            },
          );
        },
      ),
      const SizedBox(width: 20),
      StreamBuilder<List<String>>(
        stream: favs.favoritesStream(uid),
        builder: (_, snap) {
          final isFav = (snap.data ?? []).contains(product.id);
          return GestureDetector(
            onTap: () {
              if (isGuest) { onRequireLogin(); return; }
              favs.toggleFavorite(uid: uid, productId: product.id,
                  productName: product.name, productImage: product.firstImage);
            },
            child: Row(children: [
              Icon(isFav ? Icons.bookmark : Icons.bookmark_outline,
                  color: isFav ? colors.accent : colors.textSecondary, size: 20),
              const SizedBox(width: 4),
              Text(isFav ? 'محفوظ' : 'حفظ',
                  style: TextStyle(fontSize: 13, color: colors.textSecondary)),
            ]),
          );
        },
      ),
      const Spacer(),
      GestureDetector(
        onTap: onShare,
        child: Row(children: [
          Icon(Icons.share_outlined, color: colors.textSecondary, size: 20),
          const SizedBox(width: 4),
          Text('مشاركة', style: TextStyle(fontSize: 13, color: colors.textSecondary)),
        ]),
      ),
    ]);
  }
}

// ── قسم الوصف ────────────────────────────────────────────────────────────────
class _DescriptionSection extends StatelessWidget {
  final String description;
  const _DescriptionSection({required this.description});

  @override
  Widget build(BuildContext context) {
    if (description.trim().isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('الوصف', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(description, style: TextStyle(fontSize: 14, color: colors.textSecondary, height: 1.6)),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  ✅ جديد — قسم المواصفات (Specifications). شرطي بالكامل حسب
//  product.attributes (خصائص وصفية isVariant=false من Universal Product
//  Engine — مثال: الرام، المعالج، البطارية، نوع القماش). منتج قديم/بسيط
//  بلا attributes (الحالة الافتراضية) لا يُبنى له هذا القسم إطلاقاً —
//  Fallback كامل، بلا أي تغيير على أي منتج موجود.
// ═══════════════════════════════════════════════════════════════════════════
class _SpecificationsSection extends StatelessWidget {
  final Map<String, String> attributes;
  const _SpecificationsSection({required this.attributes});

  @override
  Widget build(BuildContext context) {
    if (attributes.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    final entries = attributes.entries.toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('المواصفات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: List.generate(entries.length, (i) {
            final e = entries[i];
            final isLast = i == entries.length - 1;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: i.isEven ? colors.surface : colors.background,
                borderRadius: BorderRadius.vertical(
                  top: i == 0 ? const Radius.circular(11) : Radius.zero,
                  bottom: isLast ? const Radius.circular(11) : Radius.zero,
                ),
                border: isLast ? null : Border(bottom: BorderSide(color: colors.divider)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 2,
                  child: Text(attributeDisplayLabel(e.key),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.textPrimary)),
                ),
                Expanded(
                  flex: 3,
                  child: Text(e.value, style: TextStyle(fontSize: 13, color: colors.textSecondary)),
                ),
              ]),
            );
          }),
        ),
      ),
    ]);
  }
}

// ── عداد الكمية ──────────────────────────────────────────────────────────────
class _QuantitySelector extends StatelessWidget {
  final int qty;
  final int maxStock;
  final ValueChanged<int> onChanged;
  const _QuantitySelector({required this.qty, required this.maxStock, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(children: [
      const Text('الكمية:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      const SizedBox(width: 16),
      Container(
        decoration: BoxDecoration(border: Border.all(color: colors.border), borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          IconButton(icon: const Icon(Icons.remove), iconSize: 20,
              onPressed: qty > 1 ? () => onChanged(qty - 1) : null),
          Text('$qty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          IconButton(icon: const Icon(Icons.add), iconSize: 20,
              onPressed: qty < maxStock ? () => onChanged(qty + 1) : null),
        ]),
      ),
    ]);
  }
}

// ── صف زرَي "إضافة للسلة" و"شراء الآن" ──────────────────────────────────────
class _PurchaseButtonsRow extends StatelessWidget {
  final bool canPurchase;
  final bool inCart;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;
  const _PurchaseButtonsRow({
    required this.canPurchase,
    required this.inCart,
    required this.onAddToCart,
    required this.onBuyNow,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(children: [
      Expanded(child: OutlinedButton.icon(
        onPressed: canPurchase ? onAddToCart : null,
        icon: Icon(inCart ? Icons.shopping_cart : Icons.shopping_cart_outlined),
        label: Text(inCart ? 'في السلة' : 'إضافة للسلة'),
        style: OutlinedButton.styleFrom(foregroundColor: colors.primary,
            side: BorderSide(color: colors.primary), minimumSize: const Size(0, 48)),
      )),
      const SizedBox(width: 12),
      Expanded(child: ElevatedButton(
        onPressed: canPurchase ? onBuyNow : null,
        style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48)),
        child: const Text('شراء الآن'),
      )),
    ]);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  معلومات سريعة تحت الاسم: وصف مختصر + حالة (جديد/مستعمل) + قسم فرعي مخصّص.
//  لا تُبنى أي واجهة إن لم يُدخل البائع شيئاً (منتج قديم يبقى كما هو).
// ─────────────────────────────────────────────────────────────────────────────
class _ProductQuickInfo extends StatelessWidget {
  final ProductModel product;
  const _ProductQuickInfo({required this.product});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final short = product.shortDescription.trim();
    final sub = product.customSubcategory.trim();
    final isUsed = product.condition == 'used';

    Widget chip(IconData icon, String label, Color c) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: c.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.withValues(alpha: 0.35)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: c),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
          ]),
        );

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (short.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(short,
                style: TextStyle(fontSize: 14, height: 1.5, color: colors.textSecondary)),
          ),
        Wrap(spacing: 8, runSpacing: 6, children: [
          chip(isUsed ? Icons.recycling : Icons.fiber_new_outlined,
              isUsed ? 'مستعمل' : 'جديد',
              isUsed ? const Color(0xFFEF6C00) : const Color(0xFF2E7D32)),
          if (sub.isNotEmpty) chip(Icons.label_outline, sub, colors.primary),
        ]),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  منتجات مشابهة: من نفس الفئة الجذرية (غير هذا المنتج وغير منتجات البائع نفسه
//  لأنها تظهر في قسمها). استعلام واحد عند الفتح (get وليس stream) بحدّ 12.
//  تختفي بالكامل إن لم توجد نتائج أو فشل الاستعلام.
// ─────────────────────────────────────────────────────────────────────────────
class _SimilarProductsSection extends StatefulWidget {
  final ProductModel product;
  const _SimilarProductsSection({required this.product});

  @override
  State<_SimilarProductsSection> createState() => _SimilarProductsSectionState();
}

class _SimilarProductsSectionState extends State<_SimilarProductsSection> {
  late final Future<List<ProductModel>> _future = _load();

  Future<List<ProductModel>> _load() async {
    final p = widget.product;
    if (p.category.isEmpty) return const [];
    try {
      final snap = await FirebaseFirestore.instance
          .collection('products')
          .where('category', isEqualTo: p.category)
          .limit(12)
          .get();
      return snap.docs
          .map((d) => ProductModel.fromMap(d.data(), d.id))
          .where((x) => x.id != p.id && x.sellerId != p.sellerId)
          .take(8)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return FutureBuilder<List<ProductModel>>(
      future: _future,
      builder: (ctx, snap) {
        final items = snap.data ?? const <ProductModel>[];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Divider(thickness: 8, color: colors.divider),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('منتجات مشابهة',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold, color: colors.textPrimary)),
          ),
          SizedBox(
            height: 220,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: items.length,
              itemBuilder: (_, i) => ProductCard(
                product: items[i],
                onTap: () => Navigator.pushReplacement(
                  ctx,
                  MaterialPageRoute(builder: (_) => ProductDetailScreen(product: items[i])),
                ),
              ),
            ),
          ),
          Divider(thickness: 8, color: colors.divider),
        ]);
      },
    );
  }
}
