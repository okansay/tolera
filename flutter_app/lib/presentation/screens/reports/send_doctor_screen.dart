import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/profile_provider.dart';
import '../../../domain/providers/reports_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/app_toggle.dart';
import '../../widgets/common/app_top_bar.dart';

/// Hekime rapor: e-postayla gönder ya da PDF'i paylaş (WhatsApp, e-posta
/// uygulaması vb.). Sunucu gerçek sonucu döndürür; "gönderildi" ekranı yalnızca
/// e-posta gerçekten çıktığında açılır.
class SendDoctorScreen extends ConsumerStatefulWidget {
  const SendDoctorScreen({super.key});

  @override
  ConsumerState<SendDoctorScreen> createState() => _SendDoctorScreenState();
}

class _SendDoctorScreenState extends ConsumerState<SendDoctorScreen> {
  int _rangeIdx = 1; // varsayılan: son 1 ay
  static const _rangeOptions = <(String label, int days)>[
    ('Son 7 gün', 7),
    ('Son 1 ay', 30),
    ('3 ay', 90),
    ('6 ay', 180),
    ('1 yıl', 365),
  ];

  final Map<String, bool> _include = {
    'summary': true,
    'timeline': true,
    'courses': true,
    'adherence': true,
    'diary': true,
    'reactions': true,
    'questionnaires': true,
    'stings': true,
    'medications': true,
  };

  final _email = TextEditingController();
  final _name = TextEditingController();
  final _note = TextEditingController();
  bool _editRecipient = false;
  bool _saveToProfile = true;
  bool _sending = false;
  bool _sharing = false;
  String? _emailError;

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  DateTime get _to {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  DateTime get _from => _to.subtract(Duration(days: _rangeOptions[_rangeIdx].$2 - 1));

  List<String> get _sections =>
      _include.entries.where((e) => e.value).map((e) => e.key).toList();

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  static final _mailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  Future<void> _send(UserProfile? p) async {
    final saved = p?.doctorEmail ?? '';
    final useField = _editRecipient || saved.isEmpty;
    final email = useField ? _email.text.trim() : saved;
    if (!_mailRe.hasMatch(email)) {
      setState(() => _emailError = 'Geçerli bir e-posta adresi girin');
      return;
    }
    if (_sections.isEmpty) {
      _toast('Rapora en az bir bölüm ekleyin');
      return;
    }
    setState(() {
      _emailError = null;
      _sending = true;
    });
    final r = await ReportsRepo.send(
      dateFrom: _from,
      dateTo: _to,
      include: _sections,
      doctorEmail: useField ? email : null,
      doctorName: useField ? _name.text.trim() : null,
      saveToProfile: useField && _saveToProfile,
      note: _note.text.trim(),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    ref.invalidate(reportHistoryProvider);
    if (r.ok) {
      if (useField && _saveToProfile) ref.invalidate(profileProvider);
      context.replace('/reports/success', extra: {
        'email': r.email ?? email,
        'range': '${_fmt(_from)} – ${_fmt(_to)}',
      });
    } else {
      _showError(r.message);
    }
  }

  void _showError(String msg) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Rapor gönderilemedi', style: AppTextStyles.title),
              const SizedBox(height: 8),
              Text(msg, style: AppTextStyles.body),
              const SizedBox(height: 16),
              AppButton(
                label: 'PDF\'i paylaş',
                full: true,
                icon: const Icon(Icons.ios_share_rounded, size: 18, color: Colors.white),
                onPressed: () {
                  Navigator.pop(c);
                  _share();
                },
              ),
              const SizedBox(height: 8),
              AppButton(
                label: 'Kapat',
                variant: AppButtonVariant.ghost,
                full: true,
                onPressed: () => Navigator.pop(c),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _share() async {
    if (_sections.isEmpty) {
      _toast('Rapora en az bir bölüm ekleyin');
      return;
    }
    setState(() => _sharing = true);
    try {
      final bytes = await ReportsRepo.pdf(
          dateFrom: _from, dateTo: _to, include: _sections, share: true);
      final y = _to;
      final name =
          'AiTakip_rapor_${y.year}${y.month.toString().padLeft(2, '0')}${y.day.toString().padLeft(2, '0')}.pdf';
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
        fileNameOverrides: [name],
        subject: 'AiTakip immünoterapi takip raporu',
        text: 'AiTakip immünoterapi takip raporu (${_fmt(_from)} – ${_fmt(_to)})',
        sharePositionOrigin:
            box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
      ref.invalidate(reportHistoryProvider);
    } catch (e) {
      if (mounted) _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final p = profile.valueOrNull;
    final saved = p?.doctorEmail ?? '';
    final busy = _sending || _sharing;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Hekime Rapor', onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppSectionHeader(title: 'Alıcı'),
                    if (profile.isLoading && p == null)
                      const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))
                    else if (saved.isNotEmpty && !_editRecipient)
                      _SavedDoctor(
                        name: p?.doctorName,
                        email: saved,
                        onChange: () => setState(() {
                          _editRecipient = true;
                          _email.text = '';
                          _name.text = '';
                          _saveToProfile = false;
                        }),
                      )
                    else
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppTextField(
                              label: 'Hekimin e-posta adresi',
                              controller: _email,
                              hint: 'ornek@hastane.com',
                              keyboardType: TextInputType.emailAddress,
                              errorText: _emailError,
                              onChanged: (_) {
                                if (_emailError != null) setState(() => _emailError = null);
                              },
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              label: 'Hekim adı (isteğe bağlı)',
                              controller: _name,
                              hint: 'Dr. Ad Soyad',
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: Text('Hekim bilgilerimi profilime kaydet',
                                      style: AppTextStyles.small.copyWith(color: AppColors.ink2)),
                                ),
                                AppToggle(
                                  value: _saveToProfile,
                                  onChanged: (v) => setState(() => _saveToProfile = v),
                                ),
                              ],
                            ),
                            if (saved.isNotEmpty)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: () => setState(() {
                                    _editRecipient = false;
                                    _emailError = null;
                                  }),
                                  child: Text('Kayıtlı hekime gönder ($saved)',
                                      style: AppTextStyles.small.copyWith(
                                          color: AppColors.brand, fontWeight: FontWeight.w700)),
                                ),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                    const AppSectionHeader(title: 'Dönem'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _rangeOptions.length; i++)
                          GestureDetector(
                            onTap: () => setState(() => _rangeIdx = i),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: i == _rangeIdx ? AppColors.brand : AppColors.card,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: i == _rangeIdx ? AppColors.brand : AppColors.line,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                _rangeOptions[i].$1,
                                style: TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: i == _rangeIdx ? Colors.white : AppColors.ink2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8, left: 2),
                      child: Text('${_fmt(_from)} – ${_fmt(_to)}', style: AppTextStyles.caption),
                    ),
                    const SizedBox(height: 20),
                    const AppSectionHeader(title: 'Rapora eklenecekler'),
                    AppCard(
                      padding: 4,
                      child: Column(
                        children: [
                          _ToggleRow(
                            iconBuilder: AppIcons.user,
                            color: AppColors.brand,
                            label: 'Klinik özet',
                            sub: 'Yaş, kilo/boy, tanılar, son/sonraki uygulama, uyum, son reaksiyon, astım kontrolü',
                            value: _include['summary']!,
                            onChanged: (v) => setState(() => _include['summary'] = v),
                          ),
                          _ToggleRow(
                            iconBuilder: AppIcons.trend,
                            color: const Color(0xFF2563EB),
                            label: 'Birleşik seyir grafiği',
                            sub: 'AİT dozu, rinit ve astım skorları, kurtarıcı, FEV1, FeNO, reaksiyonlar — aylık',
                            value: _include['timeline']!,
                            onChanged: (v) => setState(() => _include['timeline'] = v),
                          ),
                          _ToggleRow(
                            iconBuilder: AppIcons.calendar,
                            color: AppColors.brand,
                            label: 'İmmünoterapi tedavileri',
                            sub: 'Ürün, yol, protokol, faz, tarihler',
                            value: _include['courses']!,
                            onChanged: (v) => setState(() => _include['courses'] = v),
                          ),
                          _ToggleRow(
                            iconBuilder: AppIcons.check,
                            color: AppColors.green,
                            label: 'Doz uyumu',
                            sub: 'Uygulanan ve atlanan dozlar',
                            value: _include['adherence']!,
                            onChanged: (v) => setState(() => _include['adherence'] = v),
                          ),
                          _ToggleRow(
                            iconBuilder: AppIcons.chart,
                            color: AppColors.yellow,
                            label: 'Belirti–ilaç günlüğü',
                            sub: 'CSMS, VAS ve haftalık özet',
                            value: _include['diary']!,
                            onChanged: (v) => setState(() => _include['diary'] = v),
                          ),
                          _ToggleRow(
                            iconBuilder: AppIcons.alert,
                            color: AppColors.red,
                            label: 'Yan etkiler',
                            sub: 'WAO derecesiyle reaksiyon kayıtları',
                            value: _include['reactions']!,
                            onChanged: (v) => setState(() => _include['reactions'] = v),
                          ),
                          _ToggleRow(
                            iconBuilder: AppIcons.heart,
                            color: AppColors.rose,
                            label: 'Ölçekler',
                            sub: 'Kontrol ve hayat kalitesi puanları',
                            value: _include['questionnaires']!,
                            onChanged: (v) => setState(() => _include['questionnaires'] = v),
                          ),
                          _ToggleRow(
                            iconBuilder: AppIcons.flower,
                            color: const Color(0xFFD98E04),
                            label: 'Arı sokmaları',
                            sub: 'Yalnızca venom tedavisinde',
                            value: _include['stings']!,
                            onChanged: (v) => setState(() => _include['stings'] = v),
                          ),
                          _ToggleRow(
                            iconBuilder: AppIcons.pill,
                            color: AppColors.lavender,
                            label: 'Semptomatik ilaçlar',
                            sub: 'Kullandığın diğer ilaçlar',
                            value: _include['medications']!,
                            onChanged: (v) => setState(() => _include['medications'] = v),
                            last: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const AppSectionHeader(title: 'Hekime not'),
                    AppTextField(
                      label: 'İsteğe bağlı — e-postanın içinde görünür',
                      controller: _note,
                      hint: 'Örn. son iki haftadır gece öksürüğü arttı',
                      maxLines: 3,
                      maxLength: 1000,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Rapor, e-postanın ekinde PDF olarak gider. Hekim yanıtlarsa yanıt '
                      'senin e-posta adresine gelir. E-posta görünmezse hekiminden '
                      'gereksiz (spam) klasörüne bakmasını isteyebilirsin.',
                      style: AppTextStyles.caption.copyWith(height: 1.5),
                    ),
                    const SizedBox(height: 20),
                    const _History(),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: _sharing ? 'Hazırlanıyor…' : 'PDF paylaş',
                      variant: AppButtonVariant.ghost,
                      size: AppButtonSize.lg,
                      full: true,
                      icon: const Icon(Icons.ios_share_rounded, size: 18, color: AppColors.brand),
                      onPressed: busy ? null : _share,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: AppButton(
                      label: _sending ? 'Gönderiliyor…' : 'E-postayla gönder',
                      size: AppButtonSize.lg,
                      full: true,
                      icon: AppIcons.send(18, Colors.white),
                      onPressed: busy || profile.isLoading && p == null ? null : () => _send(p),
                    ),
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

class _SavedDoctor extends StatelessWidget {
  const _SavedDoctor({required this.name, required this.email, required this.onChange});
  final String? name;
  final String email;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final hasName = name != null && name!.isNotEmpty;
    return AppCard(
      background: AppColors.brandSoft,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.medical_services_rounded, size: 24, color: AppColors.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(hasName ? name! : 'Kayıtlı hekim', style: AppTextStyles.bodyBold),
                const SizedBox(height: 2),
                Text(email,
                    style: AppTextStyles.small
                        .copyWith(color: AppColors.brand, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          TextButton(onPressed: onChange, child: const Text('Değiştir')),
        ],
      ),
    );
  }
}

class _History extends ConsumerWidget {
  const _History();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(reportHistoryProvider);
    final items = h.valueOrNull ?? const <ReportLogItem>[];
    if (items.isEmpty) return const SizedBox.shrink();
    String two(int v) => v.toString().padLeft(2, '0');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(title: 'Son gönderimler'),
        AppCard(
          padding: 4,
          child: Column(
            children: [
              for (final (i, e) in items.take(5).indexed)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: i == (items.length < 5 ? items.length : 5) - 1
                          ? BorderSide.none
                          : const BorderSide(color: AppColors.lineSoft),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        e.channel == 'share' ? Icons.ios_share_rounded : Icons.mail_outline_rounded,
                        size: 18,
                        color: AppColors.ink3,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.channel == 'share' ? 'PDF paylaşıldı' : (e.email ?? 'E-posta'),
                              style: AppTextStyles.small
                                  .copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${two(e.sentAt.day)}.${two(e.sentAt.month)}.${e.sentAt.year} '
                              '${two(e.sentAt.hour)}:${two(e.sentAt.minute)}',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                      _StatusPill(e.status),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = switch (status) {
      'sent' => ('Gönderildi', AppColors.green, AppColors.greenSoft),
      'shared' => ('Paylaşıldı', AppColors.brand, AppColors.brandSoft),
      _ => ('Gönderilemedi', AppColors.red, AppColors.redSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(label,
          style: TextStyle(
              fontFamily: 'PlusJakartaSans', fontSize: 12.5, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.iconBuilder,
    required this.color,
    required this.label,
    required this.sub,
    required this.value,
    required this.onChanged,
    this.last = false,
  });

  final Widget Function(double, Color) iconBuilder;
  final Color color;
  final String label;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: last ? BorderSide.none : const BorderSide(color: AppColors.lineSoft),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: iconBuilder(20, color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
                Text(sub, style: AppTextStyles.caption),
              ],
            ),
          ),
          AppToggle(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
