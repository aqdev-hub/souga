// lib/screens/seller/ai_product_fill_sheet.dart
//
// ✅ شاشة «تعبئة تلقائية بالذكاء الاصطناعي»: يختار البائع صور المنتج (الرئيسية + الجانبية +
// صور الألوان/المقاسات إن وُجدت) ويكتب شرحاً قصيراً (السعر، المقاسات، الكمية، العملة...)
// ثم يحلّل الذكاء الاصطناعي ويعبّئ حقول النموذج: الفئة، الاسم، الوصفان، الخصائص، الألوان،
// وتوزيع الصور في أماكنها. كل شيء قابل للمراجعة والتعديل قبل النشر، والإدخال اليدوي يبقى كما هو.
//
// الخطوات: رفع الصور إلى ImageKit (نفس مسار النموذج) ← /ai-fill-product ← applyAiDraft.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../controllers/add_edit_product_controller.dart';
import '../../services/ai_product_fill_service.dart';
import '../../services/imagekit_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/currencies.dart';

/// يعيد ملاحظات المراجعة إن طُبِّقت المسودة، أو null عند الإلغاء/الفشل.
Future<List<String>?> showAiProductFillSheet(BuildContext context, AddEditProductController controller) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _AiFillSheet(controller: controller),
  );
}

class _AiFillSheet extends StatefulWidget {
  final AddEditProductController controller;
  const _AiFillSheet({required this.controller});
  @override
  State<_AiFillSheet> createState() => _AiFillSheetState();
}

class _AiFillSheetState extends State<_AiFillSheet> {
  static const int _maxImages = 20;
  final List<File> _files = [];
  // ✅ في التعديل: صور المنتج الحالية تُحلَّل كما هي (بلا إعادة رفع) وتُحسب من حد الـ20
  late final List<String> _existing = widget.controller.isEditing ? widget.controller.aiExistingImageUrls().take(12).toList() : const [];
  final TextEditingController _hint = TextEditingController();
  bool _busy = false;
  String _status = '';
  String? _error;

  @override
  void dispose() {
    _hint.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final room = _maxImages - _existing.length - _files.length;
    if (room <= 0) return;
    try {
      final picked = await ImagePicker().pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
      if (picked.isEmpty || !mounted) return;
      setState(() {
        _files.addAll(picked.take(room).map((x) => File(x.path)));
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر فتح المعرض.');
    }
  }

  Future<void> _run() async {
    if ((_files.isEmpty && _existing.isEmpty) || _busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      // 1) رفع الصور (5 في الوقت نفسه) مع الحفاظ على الترتيب.
      final urls = <String>[..._existing];
      for (var s = 0; s < _files.length; s += 5) {
        if (!mounted) return;
        setState(() => _status = 'رفع الصور ${s + 1}–${(s + 5).clamp(1, _files.length)} من ${_files.length}...');
        final batch = _files.skip(s).take(5).toList();
        final res = await Future.wait(batch.map((f) => ImageKitService.uploadImage(f, 'products')));
        for (final u in res) {
          if (u != null && u.isNotEmpty) urls.add(u);
        }
      }
      if (urls.length == _existing.length && _files.isNotEmpty) {
        _fail('فشل رفع الصور. تحقق من الاتصال وحاول مجدداً.');
        return;
      }
      // 2-أ) تعديل موجَّه: في وضع التعديل مع نص مكتوب ينفّذ الذكاء ما طُلب فقط ولا يلمس غيره
      if (widget.controller.isEditing && _hint.text.trim().isNotEmpty) {
        if (!mounted) return;
        setState(() => _status = 'ذكاء سوجا ينفّذ التعديل المطلوب...');
        final er = await AiProductFillService.edit(
          instruction: _hint.text.trim(),
          imageUrls: urls,
          current: widget.controller.aiCurrentSnapshot(),
          newImageIndexes: [for (var i = _existing.length; i < urls.length; i++) i],
        );
        if (!mounted) return;
        if (er.error != null) { _fail(er.error!); return; }
        if (!er.understood || (er.ops.isEmpty && er.question.isNotEmpty)) {
          _fail(er.question.isNotEmpty ? er.question : 'لم أفهم التعديل المطلوب. أعد صياغته بوضوح.');
          return;
        }
        final notes = await widget.controller.applyAiEditOps(er.ops, urls);
        final uploaded = urls.length - _existing.length;
        if (uploaded < _files.length) notes.add('تعذّر رفع ${_files.length - uploaded} صورة — أضفها يدوياً.');
        final out = <String>[
          if (er.summary.isNotEmpty) '✅ ${er.summary}' else '✅ نُفّذ التعديل المطلوب فقط.',
          ...er.warnings,
          ...notes,
        ];
        if (mounted) Navigator.of(context).pop(out);
        return;
      }
      // 2) التحليل
      if (!mounted) return;
      setState(() => _status = 'ذكاء سوجا يحلّل المنتج... (قد يستغرق حتى دقيقة)');
      final r = await AiProductFillService.fill(
        imageUrls: urls,
        hint: _hint.text.trim(),
        categories: widget.controller.aiCategoryOptions(),
        roots: widget.controller.aiRootOptions(),
        currencies: [for (final c in kSelectableCurrencies) c.code],
      );
      if (!mounted) return;
      final draft = r.draft;
      if (draft == null) {
        _fail(r.error ?? 'تعذّر التحليل.');
        return;
      }
      // 3) التطبيق على النموذج
      setState(() => _status = 'تعبئة الحقول...');
      final editing = widget.controller.isEditing;
      final notes = editing
          ? await widget.controller.applyAiDraftToExisting(draft, urls, existingCount: _existing.length)
          : await widget.controller.applyAiDraft(draft, urls);
      final uploaded = urls.length - _existing.length;
      if (uploaded < _files.length) {
        notes.add('تعذّر رفع ${_files.length - uploaded} صورة — أضفها يدوياً.');
      }
      if (mounted) Navigator.of(context).pop(notes);
    } catch (_) {
      _fail('حدث خطأ غير متوقع. حاول مجدداً أو أدخل البيانات يدوياً.');
    }
  }

  void _fail(String msg) {
    if (!mounted) return;
    setState(() { _busy = false; _status = ''; _error = msg; });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Icon(Icons.auto_awesome, color: colors.accent),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('تعبئة تلقائية بذكاء سوجا',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ),
            ]),
            const SizedBox(height: 6),
            Text(
              'أضف صور المنتج (الرئيسية والجانبية وصور الألوان/المقاسات إن وُجدت) واكتب شرحاً قصيراً. '
              'سأحدّد الفئة وأكتب الاسم والوصفين وأستخرج الخصائص والألوان وأضع كل صورة في مكانها، '
              'وتراجع كل شيء وتعدّله قبل النشر.',
              style: TextStyle(fontSize: 12.5, color: colors.textSecondary, height: 1.5),
            ),
            if (widget.controller.isEditing) ...[
              const SizedBox(height: 6),
              Text(
                'وضع التعديل — اكتب التعديل المطلوب بالضبط (مثال: «أضف اللونين الأزرق والأسود مع صورتيهما» '
                'أو «غيّر الأحمر إلى عنابي») وأرفق الصور الجديدة، فيُنفَّذ هذا فقط ولا يُمسّ غيره. '
                'اتركه فارغاً للتحديث الآمن العام (الاسم والوصفان والخصائص الفارغة والصور الجديدة). '
                'لا يحذف ولا يغيّر السعر أو الكمية أو العملة أو الفئة.',
                style: TextStyle(fontSize: 11.5, color: colors.accent, height: 1.5),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 92,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                if (_existing.length + _files.length < _maxImages)
                  GestureDetector(
                    onTap: _busy ? null : _pick,
                    child: Container(
                      width: 84, margin: const EdgeInsetsDirectional.only(end: 8),
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.accent, width: 1.4),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.add_photo_alternate_outlined, color: colors.accent),
                        const SizedBox(height: 4),
                        Text('${_existing.length + _files.length}/$_maxImages', style: TextStyle(fontSize: 11, color: colors.textSecondary)),
                      ]),
                    ),
                  ),
                for (final u in _existing)
                  Container(
                    width: 84, margin: const EdgeInsetsDirectional.only(end: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.border),
                      image: DecorationImage(image: NetworkImage(ImageKitService.productUrl(u)), fit: BoxFit.cover),
                    ),
                  ),
                for (var i = 0; i < _files.length; i++)
                  Stack(children: [
                    Container(
                      width: 84, margin: const EdgeInsetsDirectional.only(end: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        image: DecorationImage(image: FileImage(_files[i]), fit: BoxFit.cover),
                      ),
                    ),
                    if (!_busy)
                      PositionedDirectional(
                        top: 2, end: 10,
                        child: GestureDetector(
                          onTap: () => setState(() => _files.removeAt(i)),
                          child: const CircleAvatar(radius: 10, backgroundColor: Colors.black54,
                              child: Icon(Icons.close, size: 13, color: Colors.white)),
                        ),
                      ),
                  ]),
              ]),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _hint,
              enabled: !_busy,
              onChanged: (_) => setState(() {}),
              minLines: 3,
              maxLines: 6,
              maxLength: 3000,
              decoration: InputDecoration(
                labelText: widget.controller.isEditing ? 'التعديل المطلوب (اختياري)' : 'شرح المنتج (اختياري لكنه يرفع الدقة)',
                hintText: widget.controller.isEditing
                    ? 'مثال: أضف اللون الأزرق والأسود مع صورتيهما — أو: غيّر اسم المنتج إلى ...'
                    : 'مثال: فستان أطفال، السعر 12500 ريال يمني، المقاسات من 1 إلى 7 سنوات، الكمية 30، الألوان أخضر وبنفسجي، قطن',
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: TextStyle(color: colors.error, fontSize: 12.5)),
            ],
            const SizedBox(height: 10),
            if (_busy)
              Row(children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 10),
                Expanded(child: Text(_status, style: TextStyle(fontSize: 12.5, color: colors.textSecondary))),
              ])
            else
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: (_files.isEmpty && _existing.isEmpty) ? null : _run,
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(widget.controller.isEditing && _hint.text.trim().isNotEmpty ? 'نفّذ التعديل' : 'حلّل وعبّئ الحقول'),
                ),
              ),
            const SizedBox(height: 4),
            Text('ذكاء سوجا قد يخطئ: راجع الاسم والأسعار والخيارات قبل النشر.',
                style: TextStyle(fontSize: 11, color: colors.textHint)),
          ]),
        ),
      ),
    );
  }
}
