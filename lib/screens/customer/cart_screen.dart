// lib/screens/customer/cart_screen.dart

import '../../utils/option_labels.dart';
import 'package:flutter/material.dart';
import '../../widgets/login_required_dialog.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../widgets/purchase_guide.dart';
import '../../services/purchase_guide_flow.dart';
import '../../utils/app_colors.dart';
import '../../widgets/product/product_gallery_view.dart' show ProductImageFrame;
import 'checkout_screen.dart';
import '../../utils/currencies.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final isGuest = context.watch<AuthProvider>().isGuest;
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('السلة'),
        actions: [
          if (!cart.isEmpty)
            TextButton(
              onPressed: () => showDialog(context: context, builder: (_) => AlertDialog(
                title: const Text('إفراغ السلة'),
                content: const Text('هل تريد إفراغ السلة؟'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
                  TextButton(onPressed: () { context.read<CartProvider>().clearCart(); Navigator.pop(context); },
                      child: Text('إفراغ', style: TextStyle(color: context.colors.error))),
                ],
              )),
              child: const Text('إفراغ', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: cart.isEmpty
          ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.shopping_cart_outlined, size: 100, color: colors.border),
              const SizedBox(height: 16),
              Text('السلة فارغة', style: TextStyle(fontSize: 18, color: colors.textSecondary)),
              const SizedBox(height: 8),
              Text('أضف منتجات للسلة للبدء', style: TextStyle(color: colors.textHint)),
            ]))
          : Column(children: [
              Expanded(child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: cart.items.length,
                itemBuilder: (_, i) {
                  final item = cart.items[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: item.image.isNotEmpty
                            ? ProductImageFrame(
                                url: item.image, width: 70, height: 70,
                                blurBackdrop: false, memCacheWidth: 200,
                                fallback: Container(width: 70, height: 70, color: colors.border,
                                    child: const Icon(Icons.image_outlined)))
                            : Container(width: 70, height: 70, color: colors.border,
                                child: Icon(Icons.image_outlined, color: colors.textHint)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        // ✅ Variant-aware: يعرض خيارات التركيبة المختارة
                        // (Snapshot تسميات) إن وُجدت — لا شيء يُعرَض لمنتج تقليدي.
                        if (item.variantOptionValues != null && item.variantOptionValues!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            prettyVariantOptions(item.variantOptionValues!).entries.map((e) => '${e.key}: ${e.value}').join(' • '),
                            style: TextStyle(fontSize: 11.5, color: colors.textSecondary),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                          Text('${formatMoney(item.price)} ${item.currencySymbol}',
                              style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold)),
                          if (item.hasDiscount)
                            Text('${formatMoney(item.originalPrice!)} ${item.currencySymbol}',
                                style: TextStyle(
                                    fontSize: 12, color: colors.textHint,
                                    decoration: TextDecoration.lineThrough)),
                        ]),
                        const SizedBox(height: 8),
                        Row(children: [
                          Container(
                            decoration: BoxDecoration(border: Border.all(color: colors.border), borderRadius: BorderRadius.circular(8)),
                            child: Row(children: [
                              IconButton(icon: const Icon(Icons.remove, size: 16),
                                  onPressed: () => context.read<CartProvider>().updateQuantity(
                                      item.productId, item.quantity - 1, variantId: item.variantId),
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32)),
                              Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.bold)),
                              IconButton(icon: const Icon(Icons.add, size: 16),
                                  onPressed: () => context.read<CartProvider>().updateQuantity(
                                      item.productId, item.quantity + 1, variantId: item.variantId),
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32)),
                            ]),
                          ),
                          const Spacer(),
                          Text('${formatMoney(item.total)} ${item.currencySymbol}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ]),
                      ])),
                      IconButton(icon: Icon(Icons.delete_outline, color: colors.error),
                          onPressed: () => context.read<CartProvider>().removeItem(
                              item.productId, variantId: item.variantId)),
                    ])),
                  );
                },
              )),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: colors.surface,
                    boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, -2))]),
                child: Column(children: [
                  if (cart.hasMixedCurrencies)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.warning.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: colors.warning.withValues(alpha: 0.4)),
                      ),
                      child: Row(children: [
                        Icon(Icons.info_outline, size: 16, color: colors.warning),
                        const SizedBox(width: 6),
                        Expanded(child: Text(
                          'سلتك تحتوي منتجات بعملات مختلفة — سيتم إنشاء طلب منفصل لكل عملة عند الدفع.',
                          style: TextStyle(fontSize: 11.5, color: colors.warning),
                        )),
                      ]),
                    ),
                  ...cart.totalsByCurrency.entries.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text('الإجمالي (${e.key}):', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      Text('${formatMoney(e.value)} ${e.key}',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: colors.primary)),
                    ]),
                  )),
                  const SizedBox(height: 8),
                  // ✅ إرشاد الشراء: يوجّه لزر إتمام الطلب أثناء تدفق الإرشاد
                  ListenableBuilder(
                    listenable: PurchaseGuideFlow.instance,
                    builder: (context, _) => PurchaseGuide(
                      active: PurchaseGuideFlow.instance.running,
                      ring: GuideRing.fit,
                      hint: 'اضغط لإتمام طلبك',
                      // ✅ الزر بعرض كامل: شريط التلميح يتبع عرض الزر فلا يُقصّ النص
                      child: SizedBox(width: double.infinity, child: ElevatedButton(
                        onPressed: () {
                          if (isGuest) {
                            showLoginRequiredDialog(context,
                                message: 'لإتمام طلبك يجب تسجيل الدخول أو إنشاء حساب.');
                            return;
                          }
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen()));
                        },
                        child: const Text('إتمام الطلب'),
                      )),
                    ),
                  ),
                ]),
              ),
            ]),
    );
  }
}
