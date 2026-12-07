// lib/utils/order_ui.dart
//
// ✅ ألوان/أيقونات/نصوص حالات الطلب في مكان واحد (كانت مكررة في 3 شاشات).

import 'package:flutter/material.dart';
import '../models/order_model.dart';
import 'app_colors.dart';

class OrderUi {
  OrderUi._();

  static Color statusColor(SougaColors c, OrderModel o) {
    switch (o.status) {
      case OrderModel.pending:
        return o.awaitingBuyerPayment ? c.textSecondary : c.warning;
      case OrderModel.confirmed:
        return c.info;
      case OrderModel.shipped:
        return c.primary;
      case OrderModel.delivered:
      case OrderModel.completed:
        return c.success;
      case OrderModel.cancelled:
      case OrderModel.deliveryFailed:
        return c.error;
      case OrderModel.disputed:
        return c.warning;
      default:
        return c.textSecondary;
    }
  }

  static IconData statusIcon(OrderModel o) {
    switch (o.status) {
      case OrderModel.pending:
        return o.awaitingBuyerPayment ? Icons.payments_outlined : Icons.hourglass_empty;
      case OrderModel.confirmed:
        return Icons.inventory_2_outlined;
      case OrderModel.shipped:
        return Icons.local_shipping_outlined;
      case OrderModel.delivered:
        return Icons.done_all;
      case OrderModel.completed:
        return Icons.verified_outlined;
      case OrderModel.cancelled:
        return Icons.cancel_outlined;
      case OrderModel.deliveryFailed:
        return Icons.assignment_return_outlined;
      case OrderModel.disputed:
        return Icons.gavel_outlined;
      default:
        return Icons.help_outline;
    }
  }

  static String money(double v, String symbol) {
    final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    return '$s $symbol';
  }

  /// "قبل 5 د" / "بعد 3 س" — لعرض المهل بشكل بشري.
  static String remaining(DateTime? due) {
    if (due == null) return '';
    final d = due.difference(DateTime.now());
    if (d.isNegative) return 'انتهت المهلة';
    if (d.inMinutes < 60) return 'تنتهي بعد ${d.inMinutes.clamp(1, 59)} دقيقة';
    if (d.inHours < 24) return 'تنتهي بعد ${d.inHours} ساعة';
    return 'تنتهي بعد ${d.inDays} يوم';
  }

  static String dateTime(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}/${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  static const _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  /// ✅ «20 نوفمبر 2026 • 08:45 ص» بتوقيت جهاز المستخدم (toLocal).
  /// بلا اعتماد على intl/locale حتى لا يتطلب initializeDateFormatting.
  static String orderDateTime(DateTime d) {
    final l = d.toLocal();
    final h12 = l.hour % 12 == 0 ? 12 : l.hour % 12;
    final mm = l.minute.toString().padLeft(2, '0');
    final ap = l.hour < 12 ? 'ص' : 'م';
    return '${l.day} ${_months[l.month - 1]} ${l.year} • ${h12.toString().padLeft(2, '0')}:$mm $ap';
  }

  /// نص تاريخ إنشاء الطلب أو null إن لم يكن مسجلاً (طلب قديم) — لا نخترع وقتاً.
  static String? createdAtLabel(OrderModel o) =>
      o.hasCreatedAt ? orderDateTime(o.createdAt) : null;

  static const Map<String, String> disputeReasons = {
    'not_received': 'لم أستلم الطلب',
    'damaged': 'المنتج تالف',
    'not_as_described': 'يختلف عن الوصف',
    'missing_items': 'ناقص / ناقصة قطع',
    'other': 'سبب آخر',
  };

  static const Map<String, String> failReasons = {
    'refused': 'رفض المشتري الاستلام',
    'unreachable': 'لم يرد على الهاتف',
    'wrong_address': 'العنوان غير صحيح',
    'other': 'سبب آخر',
  };

  static SnackBar snack(BuildContext context, String msg, {bool error = false}) {
    final c = context.colors;
    return SnackBar(
      content: Text(msg),
      backgroundColor: error ? c.error : c.success,
    );
  }
}
