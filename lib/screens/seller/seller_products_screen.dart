// lib/screens/seller/seller_products_screen.dart
//
// ✅ Universal Product Engine — الوجهة الافتراضية لإضافة/تعديل منتج
// أصبحت الآن `ProductFormStepperScreen` (بموافقة صريحة)، بدل
// `add_product_screen.dart` القديم. الملف القديم لم يُحذَف بعد عمداً
// (راجع HANDOFF.md) — يبقى كخيار تراجع سريع لو ظهرت مشكلة غير متوقعة
// بعد أول تشغيل فعلي على SDK حقيقي.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/imagekit_service.dart';
import '../../services/marketing_service.dart';
import '../../services/seo_rebuild_service.dart';
import '../../services/share_options_sheet.dart' show sougaFirstVideoUrl;
import '../../utils/app_colors.dart';
import '../../utils/search_text.dart';
import '../../widgets/product_sort_menu.dart';
import '../../widgets/product/product_gallery_view.dart' show ProductImageFrame;
import 'product_form_stepper_screen.dart';
import 'offer_sheet.dart';
import '../../widgets/offer_widgets.dart';
import '../../utils/currencies.dart';

// ── أسماء التصنيفات بالعربية — تُستخدم فقط لبناء سياق إعلان الذكاء الاصطناعي ──
const List<Map<String, String>> _kSellerProductCategories = [
  {'id': 'electronics', 'name': 'إلكترونيات'},
  {'id': 'clothes',     'name': 'ملابس'},
  {'id': 'food',        'name': 'طعام'},
  {'id': 'home',        'name': 'منزل'},
  {'id': 'sports',      'name': 'رياضة'},
  {'id': 'books',       'name': 'كتب'},
  {'id': 'other',       'name': 'أخرى'},
  {'id': 'perfumes',    'name': 'عطور'},
  {'id': 'accessories', 'name': 'اكسسوارات'},
];

String _categoryDisplayName(String id) {
  final match = _kSellerProductCategories.firstWhere(
    (c) => c['id'] == id,
    orElse: () => {'id': id, 'name': id},
  );
  return match['name'] ?? id;
}

class SellerProductsScreen extends StatefulWidget {
  const SellerProductsScreen({super.key});

  @override
  State<SellerProductsScreen> createState() => _SellerProductsScreenState();
}

class _SellerProductsScreenState extends State<SellerProductsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  ProductSort _sort = ProductSort.newest;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _deleteProduct(BuildContext context, String productId) async {
    final colors = context.colors;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف المنتج'),
        content: const Text('هل أنت متأكد من حذف هذا المنتج؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('حذف', style: TextStyle(color: colors.error))),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance.collection('products').doc(productId).delete();
      // ✅ إعادة بناء صفحات SEO الثابتة في الخلفية بعد الحذف — بدون انتظار
      // المستخدم (وإلا ستبقى صفحة SEO للمنتج المحذوف متاحة على Hosting).
      unawaited(SeoRebuildService.triggerRebuild(reason: 'product_deleted:$productId'));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('تم حذف المنتج'), backgroundColor: colors.success),
        );
      }
    }
  }

  // ── فتح شاشة الإعلان التسويقي بالذكاء الاصطناعي لمنتج منشور بالفعل ──────────
  void _openMarketingAd(BuildContext context, ProductModel p) {
    final user = context.read<AuthProvider>().currentUser;
    final storeName = (user?.storeName.isNotEmpty ?? false)
        ? user!.storeName
        : (user?.name.isNotEmpty ?? false)
            ? user!.name
            : p.sellerName;

    Navigator.push(context, MaterialPageRoute(
      builder: (_) => MarketingAdScreen(
        productId:          p.id,
        productName:        p.name,
        productDescription: p.description,
        productPrice:       p.price.toStringAsFixed(2),
        storeName:          storeName,
        category:           _categoryDisplayName(p.category),
        productImageUrl:    p.firstImage.isNotEmpty
            ? ImageKitService.productUrl(p.firstImage) : '',
        productImageUrls:   p.images.map(ImageKitService.productFullUrl).toList(),
        productVideoUrl:    sougaFirstVideoUrl(p.gallery),
        currencyCode:       p.currencyCode,
        offerPercent:       p.isOfferLive ? p.offerPercent : 0,
        regularPrice:       p.regularPrice.toStringAsFixed(2),
        offerEndsAt:        p.dealEndsAt,
      ),
    ));
  }

  void _openProductForm(BuildContext context, {ProductModel? product}) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => ProductFormStepperScreen(product: product),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser!;
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(title: const Text('منتجاتي')),
      body: Column(children: [
        // ✅ بحث + فرز (قائمة اختيار)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث في منتجاتك...',
                  hintStyle: const TextStyle(fontSize: 13),
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          }),
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.border),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ProductSortButton(sort: _sort, onChanged: (s) => setState(() => _sort = s)),
          ]),
        ),
        Expanded(child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('products')
            .where('sellerId', isEqualTo: user.uid)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.inventory_2_outlined, size: 100, color: colors.border),
                const SizedBox(height: 16),
                Text('لا توجد منتجات بعد',
                    style: TextStyle(fontSize: 18, color: colors.textSecondary)),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => _openProductForm(context),
                  icon: const Icon(Icons.add),
                  label: const Text('أضف أول منتج'),
                ),
              ]),
            );
          }

          var products = snapshot.data!.docs
              .map((d) => ProductModel.fromMap(d.data() as Map<String, dynamic>, d.id))
              .toList();
          final q = normalizeSearch(_query);
          if (q.isNotEmpty) {
            products = products.where((p) => searchMatches(p.name, q)).toList();
          }
          products = sortProducts(products, _sort);
          if (products.isEmpty) {
            return Center(child: Text('لا توجد نتائج مطابقة',
                style: TextStyle(color: colors.textSecondary)));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: products.length,
            itemBuilder: (_, i) {
              final p = products[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: p.firstImage.isNotEmpty
                        ? ProductImageFrame(
                            url: p.firstImage, width: 60, height: 60,
                            blurBackdrop: false, memCacheWidth: 200,
                            fallback: Container(
                                width: 60, height: 60, color: colors.border,
                                child: const Icon(Icons.image_outlined)))
                        : Container(
                            width: 60, height: 60, color: colors.border,
                            child: Icon(Icons.image_outlined, color: colors.textHint)),
                  ),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${formatMoney(p.price)} ${p.currencySymbol}',
                        style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold)),
                    if (p.isOfferLive && p.dealEndsAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(children: [
                          OfferBadge(percent: p.offerPercent),
                          const SizedBox(width: 6),
                          OfferMiniTimer(endsAt: p.dealEndsAt!),
                        ]),
                      ),
                    Text(p.hasVariants ? 'منتج بمتغيرات' : 'الكمية: ${p.stock}',
                        style: TextStyle(fontSize: 12, color: colors.textSecondary)),
                  ]),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.local_fire_department_rounded,
                          color: p.isOfferLive ? colors.error : colors.textHint),
                      tooltip: p.isOfferLive ? 'العرض الخاص (فعّال)' : 'عرض خاص بعدّاد',
                      onPressed: () => showOfferSheet(context, p),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.auto_awesome, color: Color(0xFFE1306C)),
                      tooltip: 'إعلان تسويقي بذكاء سوجا',
                      onPressed: () => _openMarketingAd(context, p),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.edit_outlined, color: colors.primary),
                      tooltip: 'تعديل المنتج',
                      onPressed: () => _openProductForm(context, product: p),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.delete_outline, color: colors.error),
                      onPressed: () => _deleteProduct(context, p.id),
                    ),
                  ]),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
      )),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openProductForm(context),
        backgroundColor: colors.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('إضافة منتج', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
