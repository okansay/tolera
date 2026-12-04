import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/legal/consent_texts.dart';
import 'app_button.dart';

/// Metni tam ekran açar. "Kabul" düğmesi metnin sonuna kadar kaydırılınca
/// etkinleşir. Kabul edilirse true döner.
Future<bool> openConsentReader(BuildContext context, ConsentDoc doc, {bool readOnly = false}) async {
  final r = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ConsentReaderScreen(doc: doc, readOnly: readOnly)),
  );
  return r ?? false;
}

class ConsentReaderScreen extends StatefulWidget {
  const ConsentReaderScreen({super.key, required this.doc, this.readOnly = false});
  final ConsentDoc doc;

  /// Ayarlar'dan yalnızca okumak için açıldığında onay düğmesi yerine "Kapat".
  final bool readOnly;

  @override
  State<ConsentReaderScreen> createState() => _ConsentReaderScreenState();
}

class _ConsentReaderScreenState extends State<ConsentReaderScreen> {
  final _scroll = ScrollController();
  bool _readToEnd = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_check);
    // Metin ekrana sığıyorsa kaydırma gerekmez
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _check() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    final p = max <= 0 ? 1.0 : (_scroll.offset / max).clamp(0.0, 1.0);
    final end = max <= 0 || _scroll.offset >= max - 24;
    if (p != _progress || (end && !_readToEnd)) {
      setState(() {
        _progress = p;
        if (end) _readToEnd = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.doc;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text(doc.title, style: AppTextStyles.bodyBold, overflow: TextOverflow.ellipsis),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Kapat',
          onPressed: () => Navigator.pop(context, false),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: LinearProgressIndicator(
            value: _readToEnd ? 1 : _progress,
            minHeight: 3,
            backgroundColor: AppColors.line,
            color: AppColors.brand,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final s in doc.sections) ...[
                        if (s.title != null) ...[
                          Text(s.title!, style: AppTextStyles.bodyBold.copyWith(fontSize: 15)),
                          const SizedBox(height: 6),
                        ],
                        for (final p in s.paragraphs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(p,
                                style: AppTextStyles.small
                                    .copyWith(color: AppColors.ink2, height: 1.55, fontSize: 13.5)),
                          ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: const BoxDecoration(
                color: AppColors.card,
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_readToEnd && !widget.readOnly)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.keyboard_double_arrow_down_rounded,
                              size: 18, color: AppColors.ink3),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text('Onaylamak için metni sonuna kadar okuyun',
                                style: AppTextStyles.caption, textAlign: TextAlign.center),
                          ),
                        ],
                      ),
                    ),
                  if (widget.readOnly)
                    AppButton(
                      label: 'Kapat',
                      variant: AppButtonVariant.ghost,
                      full: true,
                      size: AppButtonSize.lg,
                      onPressed: () => Navigator.pop(context, false),
                    )
                  else
                    AppButton(
                      label: doc.acceptLabel,
                      full: true,
                      size: AppButtonSize.lg,
                      onPressed: _readToEnd ? () => Navigator.pop(context, true) : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Onay satırı: kutu yalnızca metin açılıp sonuna kadar okununca işaretlenir.
/// İşaretliyken dokunmak onayı kaldırır.
class ConsentCheckRow extends StatelessWidget {
  const ConsentCheckRow({
    super.key,
    required this.doc,
    required this.accepted,
    required this.onChanged,
    required this.label,
    this.errorText,
  });

  final ConsentDoc doc;
  final bool accepted;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    Future<void> tap() async {
      if (accepted) {
        onChanged(false);
        return;
      }
      if (await openConsentReader(context, doc)) onChanged(true);
    }

    return InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: errorText != null ? AppColors.red : AppColors.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                color: accepted ? AppColors.brand : Colors.transparent,
                border: Border.all(color: accepted ? AppColors.brand : AppColors.ink4, width: 2),
                borderRadius: BorderRadius.circular(7),
              ),
              child: accepted ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: AppTextStyles.small.copyWith(color: AppColors.ink2, height: 1.5)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.description_outlined, size: 15, color: AppColors.brand),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          accepted ? '${doc.title} — okundu ✓' : '${doc.title} metnini aç ve oku',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.brand,
                            fontWeight: FontWeight.w700,
                            decoration: accepted ? null : TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 4),
                    Text(errorText!, style: AppTextStyles.caption.copyWith(color: AppColors.danger)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
