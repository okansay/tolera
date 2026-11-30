import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/profile_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_segmented.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/location_picker.dart';
import '../../../core/network/api_error.dart';
import '../../widgets/common/app_top_bar.dart';

final _profileFutureProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.profile);
    return r.data as Map<String, dynamic>;
  } on DioException {
    return null;
  }
});

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  int? _provinceCode;
  String? _district;
  final _doctorName = TextEditingController();
  final _doctorEmail = TextEditingController();
  final _doctorClinic = TextEditingController();
  final _birthCtrl = TextEditingController();
  final _diagYear = TextEditingController();
  DateTime? _birthDate;
  // Kayıt ekranıyla aynı seçenekler
  static const _genders = ['female', 'male', 'other'];
  static const _asthma = ['allergic', 'non-allergic', 'mixed', 'unknown'];
  static const _tools = ['ACT', 'ACQ'];
  int _genderIdx = 2;
  int _asthmaIdx = 3;
  int _toolIdx = 0;
  String? _error;
  bool _hydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _doctorName, _doctorEmail, _doctorClinic, _birthCtrl, _diagYear]) {
      c.dispose();
    }
    super.dispose();
  }

  void _hydrate(Map<String, dynamic> p) {
    if (_hydrated) return;
    _firstName.text = p['first_name'] as String? ?? '';
    _lastName.text = p['last_name'] as String? ?? '';
    _provinceCode = (p['province_code'] as num?)?.toInt();
    _district = p['district'] as String?;
    _doctorName.text = p['doctor_name'] as String? ?? '';
    _doctorEmail.text = p['doctor_email'] as String? ?? '';
    _doctorClinic.text = p['doctor_clinic'] as String? ?? '';
    _birthDate = DateTime.tryParse(p['birth_date'] as String? ?? '');
    _birthCtrl.text = _birthDate == null ? '' : _fmt(_birthDate!);
    _genderIdx = _idx(_genders, p['gender'], 2);
    _asthmaIdx = _idx(_asthma, p['asthma_type'], 3);
    _toolIdx = _idx(_tools, p['scoring_tool'], 0);
    _diagYear.text = (p['diagnosis_year'] as num?)?.toString() ?? '';
    _hydrated = true;
  }

  static int _idx(List<String> opts, Object? v, int fallback) {
    final i = opts.indexOf(v as String? ?? '');
    return i < 0 ? fallback : i;
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  String? _validate() {
    if (_firstName.text.trim().isEmpty || _lastName.text.trim().isEmpty) return 'Ad ve soyad boş olamaz';
    if (_birthDate == null) return 'Doğum tarihini seçin';
    final y = _diagYear.text.trim();
    if (y.isNotEmpty) {
      final n = int.tryParse(y);
      if (n == null || n < _birthDate!.year || n > DateTime.now().year) {
        return 'Tanı yılı doğum yılı ile bu yıl arasında olmalı';
      }
    }
    final mail = _doctorEmail.text.trim();
    if (mail.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(mail)) {
      return 'Hekim e-postası geçersiz';
    }
    return null;
  }

  Future<void> _save() async {
    final err = _validate();
    setState(() => _error = err);
    if (err != null) return;
    setState(() => _saving = true);
    try {
      final b = _birthDate!;
      await DioClient.instance.put(ApiConstants.profile, data: {
        'first_name': _firstName.text.trim(),
        'last_name': _lastName.text.trim(),
        'birth_date': '${b.year.toString().padLeft(4, '0')}-${b.month.toString().padLeft(2, '0')}-${b.day.toString().padLeft(2, '0')}',
        'gender': _genders[_genderIdx],
        'asthma_type': _asthma[_asthmaIdx],
        'diagnosis_year': int.tryParse(_diagYear.text.trim()),
        'scoring_tool': _tools[_toolIdx],
        'province_code': _provinceCode,
        'district': _district,
        'doctor_name': _doctorName.text.trim().isEmpty ? null : _doctorName.text.trim(),
        'doctor_email': _doctorEmail.text.trim().isEmpty ? null : _doctorEmail.text.trim(),
        'doctor_clinic': _doctorClinic.text.trim().isEmpty ? null : _doctorClinic.text.trim(),
      });
      // Invalidate BOTH caches: this screen's local one and the shared
      // global profileProvider that other screens (dashboard greeting,
      // send-doctor card) read from. Without this, the doctor name on
      // /reports/send keeps showing the previous value until app restart.
      ref.invalidate(_profileFutureProvider);
      ref.invalidate(profileProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil güncellendi')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e, fallback: 'Profil kaydedilemedi'))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(_profileFutureProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Profil', onBack: () => context.pop()),
            Expanded(
              child: profile.when(
                data: (p) {
                  if (p == null) {
                    return Center(child: Text('Profil yüklenemedi', style: AppTextStyles.small));
                  }
                  _hydrate(p);
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: AppTextField(label: 'Ad', controller: _firstName)),
                            const SizedBox(width: 10),
                            Expanded(child: AppTextField(label: 'Soyad', controller: _lastName)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        GestureDetector(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _birthDate ?? DateTime(2015),
                              firstDate: DateTime(1920),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null) {
                              setState(() {
                                _birthDate = picked;
                                _birthCtrl.text = _fmt(picked);
                              });
                            }
                          },
                          child: AbsorbPointer(
                            child: AppTextField(
                              label: 'Doğum tarihi',
                              controller: _birthCtrl,
                              hint: 'Seçmek için dokun',
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text('Cinsiyet', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        AppSegmented(
                          options: const ['Kadın', 'Erkek', 'Belirtmek istemiyorum'],
                          selected: _genderIdx,
                          onChanged: (i) => setState(() => _genderIdx = i),
                        ),
                        const SizedBox(height: 14),
                        LocationPicker(
                          provinceCode: _provinceCode,
                          district: _district,
                          onChanged: (code, d) => setState(() {
                            _provinceCode = code;
                            _district = d;
                          }),
                        ),
                        const SizedBox(height: 24),
                        Text('Astım bilgileri', style: AppTextStyles.subtitle),
                        const SizedBox(height: 12),
                        Text('Astım tipi', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        AppSegmented(
                          options: const ['Alerjik', 'Non-alerjik', 'Karışık', 'Bilmiyorum'],
                          selected: _asthmaIdx,
                          onChanged: (i) => setState(() => _asthmaIdx = i),
                          small: true,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          label: 'Tanı yılı (isteğe bağlı)',
                          controller: _diagYear,
                          hint: 'örn. 2021',
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 14),
                        Text('Değerlendirme aracı', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        AppSegmented(
                          options: const ['ACT', 'ACQ'],
                          selected: _toolIdx,
                          onChanged: (i) => setState(() => _toolIdx = i),
                        ),
                        const SizedBox(height: 24),
                        Text('Hekim Bilgileri', style: AppTextStyles.subtitle),
                        const SizedBox(height: 12),
                        AppTextField(label: 'Hekim adı', controller: _doctorName),
                        const SizedBox(height: 14),
                        AppTextField(
                          label: 'Hekim e-postası',
                          controller: _doctorEmail,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(label: 'Klinik / Hastane', controller: _doctorClinic),
                      ],
                    ),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Hata: $e')),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(_error!, style: AppTextStyles.small.copyWith(color: AppColors.red)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: AppButton(
                label: _saving ? 'Kaydediliyor…' : 'Kaydet',
                full: true,
                size: AppButtonSize.lg,
                onPressed: _saving ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
