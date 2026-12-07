// lib/widgets/order_image_viewer.dart
//
// ✅ عارض صورة المنتج داخل الطلب: Hero + تكبير/تحريك بـ InteractiveViewer
// (بلا حزم جديدة). نقر مزدوج = تكبير/إرجاع، سحب لأسفل لا يُغلق (زر إغلاق صريح).
// الصور اختيارية: هذا العارض لا يُفتح أصلاً إن لم توجد صورة.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

Future<void> showOrderImageViewer(
  BuildContext context, {
  required String url,
  required Object heroTag,
  String? caption,
}) {
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black87,
    barrierDismissible: true,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, __, ___) =>
        _OrderImageViewerPage(url: url, heroTag: heroTag, caption: caption),
    transitionsBuilder: (_, anim, __, child) =>
        FadeTransition(opacity: anim, child: child),
  ));
}

class _OrderImageViewerPage extends StatefulWidget {
  final String url;
  final Object heroTag;
  final String? caption;
  const _OrderImageViewerPage({required this.url, required this.heroTag, this.caption});

  @override
  State<_OrderImageViewerPage> createState() => _OrderImageViewerPageState();
}

class _OrderImageViewerPageState extends State<_OrderImageViewerPage> {
  final _tc = TransformationController();
  Offset _doubleTapPos = Offset.zero;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_tc.value != Matrix4.identity()) {
      _tc.value = Matrix4.identity();
    } else {
      const s = 2.5;
      final p = _doubleTapPos;
      _tc.value = Matrix4.identity()
        ..translateByDouble(-p.dx * (s - 1), -p.dy * (s - 1), 0.0, 1.0)
        ..scaleByDouble(s, s, 1.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTapDown: (d) => _doubleTapPos = d.localPosition,
            onDoubleTap: _toggleZoom,
            child: InteractiveViewer(
              transformationController: _tc,
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Hero(
                  tag: widget.heroTag,
                  child: CachedNetworkImage(
                    imageUrl: widget.url,
                    fit: BoxFit.contain,
                    placeholder: (_, __) => const Center(child: CircularProgressIndicator()),
                    errorWidget: (_, __, ___) =>
                        const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 64),
                  ),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: AlignmentDirectional.topEnd,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton(
                tooltip: 'إغلاق',
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ),
        if (widget.caption != null && widget.caption!.isNotEmpty)
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(widget.caption!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 14)),
              ),
            ),
          ),
      ]),
    );
  }
}
