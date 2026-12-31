// lib/widgets/product_card.dart
//
// ✅ إعادة تصميم كاملة (v2) — مستوحاة من مرجع تصميمي حديث لكن بهوية سوجا:
//   - شارة خصم % + السعر قبل الخصم مشطوباً (إن وُجد خصم فعلي على المنتج).
//   - زر "أضف للسلة" دائري بارز أسفل يمين البطاقة.
//   - تقييم + عدد المراجعات، اسم البائع كبديل إن لم يوجد تقييم بعد.
//   - حواف وظلال أنعم، ودعم كامل للوضع الفاتح/الداكن عبر context.colors.
//   - لا تغيير في التوقيع الخارجي (نفس المعاملات) — Drop-in replacement
//     لا يتطلب أي تعديل في الشاشات التي تستخدمه بالفعل.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/product_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/favorites_provider.dart';
import '../services/imagekit_service.dart';
import '../utils/app_colors.dart';
import 'product/product_gallery_view.dart' show ProductImageFrame;
import '../utils/currencies.dart';
import 'offer_widgets.dart';

class ProductCard extends StatelessWidget {
  final ProductModel product;
  final VoidCallback onTap;
  final bool isGrid;

  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.isGrid = false,
  });

  @override
  Widget build(BuildContext context) {
    // ✅ العرض الخاص: يعيد بناء البطاقة لحظة انتهاء العرض فيعود السعر العادي فوراً.
    return OfferExpiryRebuilder(product: product, builder: _card);
  }

  Widget _card(BuildContext context) {
    final colors = context.colors;
    final imgHeight = isGrid ? 130.0 : 112.0;

    final live = product.isOfferLive;

    // ── بنية البطاقة (مرتبة ومنتظمة) ─────────────────────────────────────
    //  [صورة بنسبة ثابتة]  شارة الخصم (يمين) • المفضلة (يسار) • عدّاد العرض الخاص (أسفل يسار الصورة)
    //  [اسم المنتج: سطران بارتفاع محجوز ← كل البطاقات متساوية]
    //  [السعر الحالي + الرمز]                                   ← سطر واحد لا يلتف ولا يتداخل (FittedBox)
    //  [السعر القديم مشطوباً + نسبة التوفير]  |  [تقييم أو اسم البائع]   [زر السلة]
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: isGrid ? null : 168,
        margin: isGrid ? null : const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          // العرض الخاص: إطار أحمر خفيف يميّزه عن بقية البطاقات
          border: live ? Border.all(color: colors.error.withValues(alpha: 0.45), width: 1.2) : null,
          boxShadow: [
            BoxShadow(
              color: (live ? colors.error : Colors.black).withValues(alpha: live ? 0.14 : 0.07),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
              child: _buildImage(context, isGrid ? double.infinity : 168, imgHeight),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // اسم المنتج: ارتفاع سطرين محجوز دائماً (13 × 1.25 × 2)
                    SizedBox(
                      height: 33,
                      child: Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                              color: colors.textPrimary, height: 1.25)),
                    ),
                    const SizedBox(height: 5),
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          // السعر الحالي — سطر واحد يتقلّص تلقائياً بدل أن يتجاوز عرض البطاقة
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic, children: [
                              Text(formatMoney(product.price),
                                  style: TextStyle(fontSize: isGrid ? 16 : 15, fontWeight: FontWeight.w800,
                                      color: live ? colors.error : colors.primary)),
                              const SizedBox(width: 3),
                              Text(product.currencySymbol,
                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600,
                                      color: live ? colors.error : colors.primary)),
                            ]),
                          ),
                          const SizedBox(height: 2),
                          // السعر قبل الخصم + نسبة الخصم، أو التقييم/البائع إن لم يوجد خصم
                          SizedBox(height: 16, child: _secondaryLine(colors)),
                        ]),
                      ),
                      const SizedBox(width: 6),
                      _QuickAddButton(product: product),
                    ]),
                  ],
                ),
              ),
            ),
          ]),

          // شارة الخصم (أعلى يمين الصورة)
          if (live)
            Positioned(top: 8, right: 8, child: OfferBadge(percent: product.offerPercent))
          else if (product.hasDiscount)
            Positioned(
              top: 8, right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: colors.error, borderRadius: BorderRadius.circular(8)),
                child: Text('-${product.discountPercent}%',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ),

          // عدّاد العرض الخاص — الزاوية السفلية اليسرى للصورة
          if (live && product.dealEndsAt != null)
            Positioned(
              top: imgHeight - 28, left: 8,
              child: OfferMiniTimer(endsAt: product.dealEndsAt!),
            ),

          // زر المفضلة
          Positioned(top: 6, left: 6, child: _FavoriteButton(product: product)),
        ]),
      ),
    );
  }

  /// السطر الثانوي: [سعر قديم مشطوب + «وفّرت X٪»] إن وُجد خصم، وإلا [تقييم] أو اسم البائع.
  Widget _secondaryLine(SougaColors colors) {
    if (product.hasDiscount) {
      return Row(children: [
        Flexible(
          child: Text(formatMoney(product.originalPrice!),
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: colors.textHint,
                  decoration: TextDecoration.lineThrough)),
        ),
        const SizedBox(width: 6),
        Text('وفّر ${product.discountPercent}%',
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: colors.success)),
      ]);
    }
    if (product.rating > 0) {
      return Row(children: [
        Icon(Icons.star_rounded, size: 13, color: colors.accent),
        const SizedBox(width: 2),
        Text(product.rating.toStringAsFixed(1),
            style: TextStyle(fontSize: 11, color: colors.textSecondary, fontWeight: FontWeight.w600)),
        if (product.reviewCount > 0) ...[
          const SizedBox(width: 2),
          Text('(${product.reviewCount})', style: TextStyle(fontSize: 10, color: colors.textHint)),
        ],
      ]);
    }
    return Text(product.sellerName, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10.5, color: colors.textSecondary));
  }

  Widget _buildImage(BuildContext context, double width, double height) {
    final colors = context.colors;
    if (product.firstImage.isNotEmpty) {
      final url = ImageKitService.productUrl(product.firstImage);
      // ✅ الإطار الموحّد: صورة كاملة بلا قص (contain) داخل مساحة البطاقة الثابتة.
      return ProductImageFrame(
        url: url, width: width, height: height,
        memCacheWidth: 320, blurSigma: 14,
        fallback: _placeholder(colors, width, height),
      );
    }
    return _placeholder(colors, width, height);
  }

  Widget _placeholder(SougaColors colors, double width, double height) {
    return Container(width: width, height: height, color: colors.border,
        child: Icon(Icons.image_outlined, size: 36, color: colors.textHint));
  }
}

// ─── زر المفضلة المصغّر ────────────────────────────────────
class _FavoriteButton extends StatelessWidget {
  final ProductModel product;
  const _FavoriteButton({required this.product});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final uid = user?.uid ?? 'guest';
    return StreamBuilder<bool>(
      stream: context.watch<FavoritesProvider>().isFavoriteStream(uid, product.id),
      builder: (_, snap) {
        final isFav = snap.data ?? false;
        return GestureDetector(
          onTap: () => context.read<FavoritesProvider>().toggleFavorite(
            uid: uid, productId: product.id,
            productName: product.name, productImage: product.firstImage,
          ),
          child: Container(
            width: 28, height: 28,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4)],
            ),
            child: Icon(isFav ? Icons.favorite : Icons.favorite_outline,
                size: 16, color: isFav ? Colors.red : context.colors.textSecondary),
          ),
        );
      },
    );
  }
}

// ─── زر إضافة سريعة للسلة ────────────────────────────────────
class _QuickAddButton extends StatelessWidget {
  final ProductModel product;
  const _QuickAddButton({required this.product});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final inCart = context.watch<CartProvider>().isInCart(product.id);
    if (product.stock <= 0) return const SizedBox();

    return GestureDetector(
      onTap: () {
        final cart = context.read<CartProvider>();
        final user = context.read<AuthProvider>().currentUser;
        if (user == null || user.uid == 'guest') {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: const Text('سجّل الدخول لإضافة منتجات للسلة'),
            backgroundColor: colors.warning,
          ));
          return;
        }
        cart.addItem(product);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('✅ أُضيف للسلة'),
          backgroundColor: colors.success,
          duration: const Duration(milliseconds: 900),
        ));
      },
      child: Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: inCart ? colors.success : colors.primary,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Icon(inCart ? Icons.check_rounded : Icons.add_shopping_cart_rounded,
            color: Colors.white, size: 16),
      ),
    );
  }
}
