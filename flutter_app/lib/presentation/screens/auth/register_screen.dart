import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/auth_provider.dart';
import '../../../domain/legal/consent_texts.dart';
import '../../widgets/common/consent_reader.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_segmented.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/location_picker.dart';
import '../../widgets/common/app_top_bar.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  int _step = 0;

  // Step 1
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pwRepeat = TextEditingController();
  String _role = 'patient';

  // Step 2
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  int? _provinceCode;
  String? _district;
  DateTime? _birthDate;
  int _genderIdx = 0;
  int _asthmaIdx = 0;

  // Step 3
  final _doctorName = TextEditingController();
  final _doctorEmail = TextEditingController();
  final _doctorClinic = TextEditingController();
  final _studyCode = TextEditingController();
  bool _hasStudyCode = false;
  int _scoringIdx = 0;
  int _langIdx = 0;
  bool _kvkkAccepted = false;
  bool _disclaimerAccepted = false;

  // Alan bazlı doğrulama hataları (anahtar = alan adı)
  final Map<String, String> _errors = {};
  final _birthCtrl = TextEditingController();

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

  @override
  void dispose() {
    for (final c in [_email, _pw, _pwRepeat, _firstName, _lastName, _doctorName, _doctorEmail, _doctorClinic, _birthCtrl, _studyCode]) {
      c.dispose();
    }
    super.dispose();
  }

  /// O adımın alanlarını doğrular; hata yoksa true.
  bool _validate(int step) {
    final e = <String, String>{};
    String? tooLong(TextEditingController c, int max, String name) =>
        c.text.trim().length > max ? '$name en fazla $max karakter olabilir' : null;
    if (step == 0) {
      final email = _email.text.trim();
      if (email.isEmpty) {
        e['email'] = 'E-posta adresini gir';
      } else if (!_emailRe.hasMatch(email) || email.length > 255) {
        e['email'] = 'Geçerli bir e-posta adresi gir (ör. ad@ornek.com)';
      }
      if (_pw.text.length < 8) {
        e['password'] = 'Şifre en az 8 karakter olmalı';
      } else if (_pw.text.length > 128) {
        e['password'] = 'Şifre en fazla 128 karakter olabilir';
      }
      if (_pwRepeat.text != _pw.text) e['password2'] = 'Şifreler eşleşmiyor';
    } else if (step == 1) {
      if (_firstName.text.trim().isEmpty) e['first_name'] = 'Adını gir';
      if (_lastName.text.trim().isEmpty) e['last_name'] = 'Soyadını gir';
      final fn = tooLong(_firstName, 100, 'Ad');
      if (fn != null) e['first_name'] = fn;
      final ln = tooLong(_lastName, 100, 'Soyad');
      if (ln != null) e['last_name'] = ln;
      if (_birthDate == null) e['birth_date'] = 'Doğum tarihini seç';
      if (_provinceCode == null) e['province'] = 'Yaşadığın ili seç';
    } else {
      final de = _doctorEmail.text.trim();
      if (de.isNotEmpty && !_emailRe.hasMatch(de)) {
        e['doctor_email'] = 'Hekim e-postası geçerli değil (boş da bırakabilirsin)';
      }
      final dn = tooLong(_doctorName, 200, 'Hekim adı');
      if (dn != null) e['doctor_name'] = dn;
      final dc = tooLong(_doctorClinic, 200, 'Klinik adı');
      if (dc != null) e['doctor_clinic'] = dc;
      if (_hasStudyCode && _studyCode.text.trim().length < 5) {
        e['study_code'] = 'Hekiminizden aldığınız takip numarasını girin (örn. NFS-012-K)';
      }
    }
    setState(() {
      _errors
        ..clear()
        ..addAll(e);
    });
    return e.isEmpty;
  }

  void _next() {
    ref.read(authProvider.notifier).clearError();
    if (!_validate(_step)) return;
    if (_step < 3) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  void _back() {
    ref.read(authProvider.notifier).clearError();
    _errors.clear();
    if (_step > 0) {
      setState(() => _step--);
    } else {
      context.pop();
    }
  }

  Future<void> _submit() async {
    if (!_kvkkAccepted || !_disclaimerAccepted) return;
    final genders = ['female', 'male', 'other'];
    final asthma = ['allergic', 'non-allergic', 'mixed', 'unknown'];

    final ok = await ref.read(authProvider.notifier).register({
      'email': _email.text.trim(),
      'password': _pw.text,
      'role': _role,
      'first_name': _firstName.text.trim(),
      'last_name': _lastName.text.trim(),
      'birth_date': '${_birthDate!.year.toString().padLeft(4, '0')}-'
          '${_birthDate!.month.toString().padLeft(2, '0')}-'
          '${_birthDate!.day.toString().padLeft(2, '0')}',
      'gender': genders[_genderIdx],
      'province_code': _provinceCode,
      if (_district != null) 'district': _district,
      'asthma_type': asthma[_asthmaIdx],
      if (_doctorName.text.trim().isNotEmpty) 'doctor_name': _doctorName.text.trim(),
      if (_doctorEmail.text.trim().isNotEmpty) 'doctor_email': _doctorEmail.text.trim().toLowerCase(),
      if (_doctorClinic.text.trim().isNotEmpty) 'doctor_clinic': _doctorClinic.text.trim(),
      'scoring_tool': ['ACT', 'ACQ'][_scoringIdx],
      'language': ['tr', 'en'][_langIdx],
      'medical_disclaimer_accepted': _disclaimerAccepted,
      'kvkk_accepted': _kvkkAccepted,
      'consent_version': consentVersion,
      if (_hasStudyCode && _studyCode.text.trim().isNotEmpty) 'study_code': _studyCode.text.trim(),
    });
    if (!mounted) return;
    if (ok) {
      // Kayıttan hemen sonra: ilaçlarını ekle ya da "sonra ekleyeceğim"
      context.go('/onboarding/meds');
      return;
    }
    // E-posta zaten kayıtlıysa / geçersizse kullanıcıyı 1. adıma götür
    final err = ref.read(authProvider).error ?? '';
    if (err.toLowerCase().contains('takip numara')) {
      setState(() {
        _step = 2;
        _errors['study_code'] = err;
      });
      return;
    }
    if (err.toLowerCase().contains('e-posta') && !err.toLowerCase().contains('hekim')) {
      setState(() {
        _step = 0;
        _errors['email'] = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Hesap Oluştur',
              subtitle: 'Adım ${_step + 1} / 4',
              onBack: _back,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= _step ? AppColors.brand : AppColors.line,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: switch (_step) {
                  0 => _buildStep1(),
                  1 => _buildStep2(),
                  2 => _buildStep3(),
                  _ => _buildSafety(),
                },
              ),
            ),
            if (auth.error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(auth.error!, style: AppTextStyles.small.copyWith(color: AppColors.red)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: AppButton(
                label: _step == 3 ? 'Anladım, hesabı oluştur' : 'Devam Et',
                full: true,
                size: AppButtonSize.lg,
                onPressed: auth.isLoading ||
                        (_step == 2 && !_kvkkAccepted) ||
                        (_step == 3 && !_disclaimerAccepted)
                    ? null
                    : _next,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Hesap bilgileri', style: AppTextStyles.headline),
        const SizedBox(height: 6),
        Text(
          'Verilerin şifreli olarak saklanır.',
          style: AppTextStyles.small.copyWith(color: AppColors.ink3),
        ),
        const SizedBox(height: 24),
        AppTextField(label: 'E-posta', controller: _email, hint: 'ornek@email.com', keyboardType: TextInputType.emailAddress, errorText: _errors['email']),
        const SizedBox(height: 14),
        AppTextField(label: 'Şifre', controller: _pw, obscure: true, hint: 'En az 8 karakter', errorText: _errors['password']),
        const SizedBox(height: 14),
        AppTextField(label: 'Şifre tekrar', controller: _pwRepeat, obscure: true, errorText: _errors['password2']),
      ],
    );
  }

  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Seni biraz tanıyalım', style: AppTextStyles.headline),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: AppTextField(label: 'Ad', controller: _firstName, errorText: _errors['first_name'])),
            const SizedBox(width: 10),
            Expanded(child: AppTextField(label: 'Soyad', controller: _lastName, errorText: _errors['last_name'])),
          ],
        ),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _birthDate ?? DateTime(1992),
              firstDate: DateTime(1920),
              lastDate: DateTime.now(),
            );
            if (picked != null) {
              setState(() {
                _birthDate = picked;
                _birthCtrl.text = '${picked.day}.${picked.month}.${picked.year}';
                _errors.remove('birth_date');
              });
            }
          },
          child: AbsorbPointer(
            child: AppTextField(
              label: 'Doğum tarihi',
              controller: _birthCtrl,
              hint: 'Seçmek için dokun',
              errorText: _errors['birth_date'],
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
          errorText: _errors['province'],
          onChanged: (code, district) => setState(() {
            _provinceCode = code;
            _district = district;
            _errors.remove('province');
          }),
        ),
        const SizedBox(height: 14),
        Text('Astım tipi', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        AppSegmented(
          options: const ['Alerjik', 'Non-alerjik', 'Karışık', 'Bilmiyorum'],
          selected: _asthmaIdx,
          onChanged: (i) => setState(() => _asthmaIdx = i),
          small: true,
        ),
      ],
    );
  }

  Widget _buildStep3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Hekim & tercihler', style: AppTextStyles.headline),
        const SizedBox(height: 24),
        AppTextField(label: 'Hekim adı (opsiyonel)', controller: _doctorName, errorText: _errors['doctor_name']),
        const SizedBox(height: 14),
        AppTextField(label: 'Hekim e-postası (opsiyonel)', controller: _doctorEmail, keyboardType: TextInputType.emailAddress, errorText: _errors['doctor_email']),
        const SizedBox(height: 14),
        AppTextField(label: 'Klinik / Hastane (opsiyonel)', controller: _doctorClinic, errorText: _errors['doctor_clinic']),
        const SizedBox(height: 18),
        Text('Araştırma katılımı', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('Hekiminiz size bir çalışma takip numarası verdi mi?',
            style: AppTextStyles.caption.copyWith(color: AppColors.ink3)),
        const SizedBox(height: 8),
        AppSegmented(
          options: const ['Yok', 'Var'],
          selected: _hasStudyCode ? 1 : 0,
          onChanged: (i) => setState(() {
            _hasStudyCode = i == 1;
            _errors.remove('study_code');
          }),
          small: true,
        ),
        if (_hasStudyCode) ...[
          const SizedBox(height: 10),
          AppTextField(
            label: 'Takip numarası',
            controller: _studyCode,
            hint: 'örn. NFS-012-K',
            errorText: _errors['study_code'],
            helperText: 'Yoksa boş bırakın; sonradan Ayarlar → Araştırma katılımı\'ndan ekleyebilirsiniz.',
          ),
        ],
        const SizedBox(height: 14),
        Text('Değerlendirme aracı', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        AppSegmented(
          options: const ['ACT', 'ACQ'],
          selected: _scoringIdx,
          onChanged: (i) => setState(() => _scoringIdx = i),
        ),
        const SizedBox(height: 14),
        Text('Dil', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        AppSegmented(
          options: const ['Türkçe', 'English'],
          selected: _langIdx,
          onChanged: (i) => setState(() => _langIdx = i),
        ),
        const SizedBox(height: 16),
        ConsentCheckRow(
          doc: kvkkDoc,
          accepted: _kvkkAccepted,
          onChanged: (v) => setState(() => _kvkkAccepted = v),
          label: 'KVKK aydınlatma metnini okudum; sağlık verilerimin işlenmesine açık rıza veriyorum. *',
        ),
      ],
    );
  }

  /// "Güvenliğiniz için" — uygulamanın tedavinin yerine geçmediği bilgisi.
  /// Onay zorunlu; zamanı sunucuda saklanır (profiles.disclaimer_accepted_at).
  Widget _buildSafety() {
    Widget item(IconData icon, String title, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: AppColors.brandSoft, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: AppColors.brand, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.bodyBold),
                    const SizedBox(height: 2),
                    Text(text, style: AppTextStyles.small.copyWith(color: AppColors.ink2, height: 1.45)),
                  ],
                ),
              ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Güvenliğiniz için', style: AppTextStyles.headline),
        const SizedBox(height: 6),
        Text('Özet aşağıda; onaylamak için tam metni açıp okuyun.', style: AppTextStyles.small.copyWith(color: AppColors.ink3)),
        const SizedBox(height: 24),
        item(Icons.medical_services_outlined, 'Tedavinin yerine geçmez',
            'NefesAl bir takip ve hatırlatma aracıdır; tanı koymaz, tedavi önermez. '
            'İlaç, doz ve eylem planı kararlarını hekiminizle birlikte verin.'),
        item(Icons.medication_outlined, 'İlaçlarınızı kendiniz değiştirmeyin',
            'Uygulamadaki uyarılar ve hatırlatmalar hekiminizin önerisinin yerine geçmez. '
            'Belirtiler kötüleşirse hekiminize başvurun.'),
        item(Icons.local_phone_outlined, 'Acil durumda 112',
            'Nefes almakta ya da konuşmakta zorlanma, dudaklarda morarma, kurtarıcı ilaca '
            'yanıt alamama gibi durumlarda vakit kaybetmeden 112\'yi arayın.'),
        item(Icons.verified_user_outlined, 'Bilgilerin doğruluğu',
            'Girdiğiniz ilaç ve ölçüm bilgileri rapora ve hatırlatmalara yansır; '
            'güncel tutmak sizin sorumluluğunuzdadır.'),
        const SizedBox(height: 4),
        ConsentCheckRow(
          doc: disclaimerDoc,
          accepted: _disclaimerAccepted,
          onChanged: (v) => setState(() => _disclaimerAccepted = v),
          label: 'NefesAl\'ın tıbbi tedavinin ve hekim önerisinin yerine geçmediğini kabul ediyorum. *',
        ),
      ],
    );
  }
}
