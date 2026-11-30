// lib/widgets/order_date_line.dart
//
// ✅ سطر «تاريخ ووقت الطلب» الموحّد للشاشات الثلاث (مدير/بائع/مشتري).
// الطلب القديم بلا createdAt → «غير متوفر» (لا نخترع وقتاً).

import 'package:flutter/material.dart';
import '../models/order_model.dart';
import '../utils/app_colors.dart';
import '../utils/order_ui.dart';

class OrderDateLine extends StatelessWidget {
  final OrderModel order;
  const OrderDateLine({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = OrderUi.createdAtLabel(order);
    return Row(children: [
      Icon(Icons.schedule_rounded, size: 14, color: c.textHint),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          label == null ? 'وقت الطلب: غير متوفر' : 'تاريخ الطلب: $label',
          style: TextStyle(fontSize: 12, color: c.textHint),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ]);
  }
}
