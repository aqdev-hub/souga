// lib/widgets/order_filter_bar.dart
//
// ✅ تصفية الطلبات (مدير/بائع):
//   • حسب منتج محدد (بحث مقيّد بالتاجر على السيرفر — ليس تصفية على العميل).
//   • حسب الحالة: الكل / الجديدة / الانتظار / قيد التجهيز / المكتملة / الملغية / المستردة ماليا
//     (+ «نزاعات» و«تحتاج إجراء» للمدير فقط).
// لا حالات جديدة تُخترع: كلها مشتقة من status/paymentStatus الموجودة أصلاً.
//
// ⚠️ «المستردة ماليا» ≠ «المستبدلة»: الأولى = أُعيد المبلغ فعلاً (paymentStatus =
// refunded | partially_refunded). الاستبدال لا توجد له حالة في النظام (النزاع قد يطلب
// المشتري فيه wanted=replace لكن لا يُسجَّل «استُبدل» كحالة)، لذا لا يُعرض كفلتر.

import 'dart:async';
import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../services/orders_api.dart';
import '../utils/app_colors.dart';
import '../utils/currencies.dart';
import '../services/imagekit_service.dart';
import 'product/product_gallery_view.dart' show ProductImageFrame;

enum OrderStatusFilter {
  all('الكل'),
  fresh('الجديدة'),
  waiting('الانتظار'),
  preparing('قيد التجهيز'),
  completed('المكتملة'),
  cancelled('الملغية'),
  refunded('المستردة ماليا'),
  disputed('نزاعات'),
  needsAction('تحتاج إجراء');

  final String label;
  const OrderStatusFilter(this.label);

  bool get adminOnly => this == disputed || this == needsAction;

  bool matches(OrderModel o) {
    switch (this) {
      case all:
        return true;
      case fresh: // طلب جديد بانتظار قبول البائع
        return o.status == OrderModel.pending && !o.awaitingBuyerPayment;
      case waiting: // بانتظار دفع المشتري/مراجعة الإثبات
        return o.awaitingBuyerPayment;
      case preparing: // مقبول (يُجهَّز) أو في الطريق
        return o.status == OrderModel.confirmed || o.status == OrderModel.shipped;
      case completed:
        return o.status == OrderModel.delivered || o.status == OrderModel.completed;
      case cancelled:
        return o.status == OrderModel.cancelled || o.status == OrderModel.deliveryFailed;
      case refunded: // أُعيد المبلغ فعلاً (كلياً أو جزئياً)
        return o.paymentStatus == 'refunded' || o.paymentStatus == 'partially_refunded';
      case disputed:
        return o.status == OrderModel.disputed;
      case needsAction:
        return o.paymentStatus == 'refund_pending' ||
            o.paymentStatus == 'awaiting_verification' ||
            o.status == OrderModel.disputed ||
            o.deliveryAttempts >= 5;
    }
  }
}

/// المنتج المُختار للتصفية.
class OrderProductFilter {
  final String id;
  final String name;
  final String image;
  const OrderProductFilter({required this.id, required this.name, this.image = ''});
}

class OrderFilterBar extends StatelessWidget {
  final OrderStatusFilter status;
  final ValueChanged<OrderStatusFilter> onStatus;
  final OrderProductFilter? product;
  final ValueChanged<OrderProductFilter?> onProduct;
  final bool isAdmin;
  /// للمدير: حصر البحث بتاجر محدد (اختياري).
  final String sellerId;

  const OrderFilterBar({
    super.key,
    required this.status,
    required this.onStatus,
    required this.product,
    required this.onProduct,
    this.isAdmin = false,
    this.sellerId = '',
  });

  Future<void> _pick(BuildContext context) async {
    final p = await showModalBottomSheet<OrderProductFilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ProductPickerSheet(sellerId: sellerId),
    );
    if (p != null) onProduct(p);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final filters = OrderStatusFilter.values.where((f) => isAdmin || !f.adminOnly).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Row(children: [
          Expanded(
            child: product == null
                ? OutlinedButton.icon(
                    onPressed: () => _pick(context),
                    icon: const Icon(Icons.inventory_2_outlined, size: 18),
                    label: Text(isAdmin ? 'تصفية الطلبات حسب منتج' : 'تصفية حسب أحد منتجاتي',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    style: OutlinedButton.styleFrom(
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  )
                : Container(
                    padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 4, 6),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.primary.withValues(alpha: 0.5)),
                    ),
                    child: Row(children: [
                      Icon(Icons.filter_alt_rounded, size: 18, color: colors.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('المنتج: ${product!.name}',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w600, color: colors.primary)),
                      ),
                      IconButton(
                        tooltip: 'تغيير المنتج',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                        onPressed: () => _pick(context),
                      ),
                      IconButton(
                        tooltip: 'إزالة التصفية',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => onProduct(null),
                      ),
                    ]),
                  ),
          ),
        ]),
      ),
      _StatusChipsRow(filters: filters, status: status, onStatus: onStatus),
    ]);
  }
}

/// صف التبويبات: يمرّر تلقائياً إلى التبويب المحدد (حين تفتح الشاشة من زر في لوحة
/// التحكم على تبويب بعيد مثل «المكتملة» يجب أن يكون ظاهراً لا مخفياً خارج الشاشة).
class _StatusChipsRow extends StatefulWidget {
  final List<OrderStatusFilter> filters;
  final OrderStatusFilter status;
  final ValueChanged<OrderStatusFilter> onStatus;
  const _StatusChipsRow({required this.filters, required this.status, required this.onStatus});
  @override
  State<_StatusChipsRow> createState() => _StatusChipsRowState();
}

class _StatusChipsRowState extends State<_StatusChipsRow> {
  final GlobalKey _selectedKey = GlobalKey();

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _selectedKey.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(ctx, alignment: 0.5, duration: const Duration(milliseconds: 250));
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(covariant _StatusChipsRow old) {
    super.didUpdateWidget(old);
    if (old.status != widget.status) _reveal();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final f in widget.filters)
            Padding(
              key: widget.status == f ? _selectedKey : null,
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(f.label),
                selected: widget.status == f,
                onSelected: (_) => widget.onStatus(f),
              ),
            ),
        ],
      ),
    );
  }
}

// ── نافذة اختيار المنتج: بحث على السيرفر مع Debounce ───────────────────────
class _ProductPickerSheet extends StatefulWidget {
  final String sellerId;
  const _ProductPickerSheet({required this.sellerId});
  @override
  State<_ProductPickerSheet> createState() => _ProductPickerSheetState();
}

class _ProductPickerSheetState extends State<_ProductPickerSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  int _seq = 0; // يتجاهل ردود البحث القديمة المتأخرة
  bool _loading = false;
  String _error = '';
  String _lastQ = '';
  List<Map<String, dynamic>> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.isEmpty) {
      setState(() { _results = const []; _error = ''; _loading = false; _lastQ = ''; });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(q));
  }

  Future<void> _search(String q) async {
    final my = ++_seq;
    setState(() { _loading = true; _error = ''; });
    final res = await OrdersApi.searchScopedProducts(q, sellerId: widget.sellerId);
    if (!mounted || my != _seq) return;
    setState(() {
      _loading = false;
      _lastQ = q;
      if (res.ok) {
        _results = (res.data['products'] as List? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      } else {
        _results = const [];
        _error = res.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) { if (v.trim().isNotEmpty) _search(v.trim()); },
              decoration: const InputDecoration(
                hintText: 'ابحث باسم المنتج…',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _error.isNotEmpty
                ? Center(child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error, textAlign: TextAlign.center,
                        style: TextStyle(color: colors.error))))
                : _results.isEmpty
                    ? Center(child: Text(
                        _lastQ.isEmpty ? 'اكتب اسم المنتج للبحث' : 'لا توجد منتجات مطابقة',
                        style: TextStyle(color: colors.textSecondary)))
                    : ListView.separated(
                        itemCount: _results.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final p = _results[i];
                          final img = (p['image'] ?? '').toString();
                          return ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: img.isEmpty
                                  ? Container(width: 44, height: 44, color: colors.border,
                                      child: Icon(Icons.image_outlined, color: colors.textHint))
                                  : ProductImageFrame(
                                      url: ImageKitService.thumbnailUrl(img),
                                      width: 44, height: 44, blurBackdrop: false, memCacheWidth: 120),
                            ),
                            title: Text((p['name'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${(p['sellerName'] ?? '').toString()} • ${formatMoney((p['price'] as num?) ?? 0)} ${(p['currencySymbol'] ?? '').toString()}',
                              style: TextStyle(fontSize: 12, color: colors.textSecondary),
                            ),
                            onTap: () => Navigator.pop(
                              context,
                              OrderProductFilter(
                                id: (p['id'] ?? '').toString(),
                                name: (p['name'] ?? '').toString(),
                                image: img,
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ]),
      ),
    );
  }
}

/// سطر سبب الإلغاء/الاسترداد (إن سُجّل) — يظهر في بطاقات الطلبات.
class OrderReasonLine extends StatelessWidget {
  final OrderModel order;
  const OrderReasonLine({super.key, required this.order});

  static String _by(String v) {
    switch (v) {
      case 'customer': return 'المشتري';
      case 'seller': return 'البائع';
      case 'admin': return 'الإدارة';
      case 'system': return 'النظام (تلقائي)';
      default: return v;
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = order;
    final c = context.colors;
    final lines = <String>[];
    if (o.status == OrderModel.cancelled || o.status == OrderModel.deliveryFailed) {
      final by = o.cancelledBy.isNotEmpty ? ' (بواسطة ${_by(o.cancelledBy)})' : '';
      lines.add('${o.status == OrderModel.cancelled ? 'سبب الإلغاء' : 'فشل التسليم'}$by: '
          '${o.cancelReason.isNotEmpty ? o.cancelReason : 'لم يُذكر سبب'}');
    }
    if (o.paymentStatus == 'refunded' || o.paymentStatus == 'partially_refunded') {
      final amt = o.refundAmount > 0 ? ' — ${formatMoney(o.refundAmount)} ${o.currencySymbol}' : '';
      lines.add(o.paymentStatus == 'refunded' ? 'استُرد المبلغ مالياً$amt' : 'استُرد جزء من المبلغ مالياً$amt');
    }
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: c.error.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(lines.join('\n'), style: TextStyle(fontSize: 12, color: c.textSecondary, height: 1.4)),
      ),
    );
  }
}
