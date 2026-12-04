import 'package:flutter/material.dart';

import '../../../core/data/tr_locations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// İl + ilçe seçici. Serbest metin yerine listeden seçim yapılır; böylece
/// polen/hava verisi her zaman doğru koordinattan gelir.
class LocationPicker extends StatefulWidget {
  const LocationPicker({
    super.key,
    required this.provinceCode,
    required this.district,
    required this.onChanged,
    this.errorText,
  });

  final int? provinceCode;
  final String? district;
  final void Function(int? provinceCode, String? district) onChanged;
  final String? errorText;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  List<TrProvince> _all = const [];

  @override
  void initState() {
    super.initState();
    TrLocations.load().then((v) {
      if (mounted) setState(() => _all = v);
    });
  }

  TrProvince? get _province {
    for (final p in _all) {
      if (p.code == widget.provinceCode) return p;
    }
    return null;
  }

  Future<void> _pickProvince() async {
    final picked = await _showSearchSheet<TrProvince>(
      title: 'İlini seç',
      items: _all,
      label: (p) => p.name,
      trailing: (p) => p.code.toString().padLeft(2, '0'),
    );
    if (picked != null) widget.onChanged(picked.code, null);
  }

  Future<void> _pickDistrict() async {
    final p = _province;
    if (p == null) return;
    final picked = await _showSearchSheet<String>(
      title: '${p.name} — ilçeni seç',
      items: p.districts,
      label: (d) => d,
    );
    if (picked != null) widget.onChanged(p.code, picked);
  }

  Future<T?> _showSearchSheet<T>({
    required String title,
    required List<T> items,
    required String Function(T) label,
    String Function(T)? trailing,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SearchSheet<T>(
        title: title,
        items: items,
        label: label,
        trailing: trailing,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _province;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _Field(
                label: 'İl',
                value: p?.name,
                hint: 'Seç',
                onTap: _all.isEmpty ? null : _pickProvince,
                error: widget.errorText != null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Field(
                label: 'İlçe (opsiyonel)',
                value: widget.district,
                hint: p == null ? 'Önce il' : 'Seç',
                onTap: p == null ? null : _pickDistrict,
              ),
            ),
          ],
        ),
        if (widget.errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(widget.errorText!,
                style: AppTextStyles.caption.copyWith(color: AppColors.danger)),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Polen ve hava kalitesi bu konuma göre gösterilir. Tam konumun saklanmaz.',
              style: AppTextStyles.caption,
            ),
          ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.value,
    required this.hint,
    required this.onTap,
    this.error = false,
  });
  final String label;
  final String? value;
  final String hint;
  final VoidCallback? onTap;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(label, style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
        ),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: onTap == null ? AppColors.bgAlt : AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: error ? AppColors.red : AppColors.line, width: error ? 1.5 : 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value ?? hint,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(
                      color: value == null ? AppColors.ink4 : AppColors.ink,
                    ),
                  ),
                ),
                const Icon(Icons.expand_more_rounded, color: AppColors.ink3),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchSheet<T> extends StatefulWidget {
  const _SearchSheet({
    required this.title,
    required this.items,
    required this.label,
    this.trailing,
  });
  final String title;
  final List<T> items;
  final String Function(T) label;
  final String Function(T)? trailing;

  @override
  State<_SearchSheet<T>> createState() => _SearchSheetState<T>();
}

class _SearchSheetState<T> extends State<_SearchSheet<T>> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = TrLocations.fold(_q);
    final items = q.isEmpty
        ? widget.items
        : widget.items.where((e) => TrLocations.fold(widget.label(e)).contains(q)).toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.75,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Text(widget.title, style: AppTextStyles.subtitle),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  autofocus: true,
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(
                    hintText: 'Ara…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: AppColors.bgAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: items.isEmpty
                    ? Center(child: Text('Sonuç yok', style: AppTextStyles.small))
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (_, i) {
                          final e = items[i];
                          return ListTile(
                            title: Text(widget.label(e), style: AppTextStyles.body),
                            trailing: widget.trailing == null
                                ? null
                                : Text(widget.trailing!(e), style: AppTextStyles.caption),
                            onTap: () => Navigator.of(context).pop(e),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
