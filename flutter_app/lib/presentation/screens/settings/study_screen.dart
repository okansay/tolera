import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/app_top_bar.dart';

/// Ayarlar → Araştırma katılımı. Hekimin panelden ürettiği takip numarası
/// girilir; hasta istediğinde çalışmadan ayrılabilir.
final studyStatusProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final r = await DioClient.instance.get(ApiConstants.studyMe);
  return Map<String, dynamic>.from(r.data as Map);
});

class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key});

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    if (_code.text.trim().length < 5) {
      setState(() => _error = 'Hekiminizden aldığınız takip numarasını girin (örn. NFS-012-K)');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await DioClient.instance.post(ApiConstants.studyJoin, data: {'code': _code.text.trim()});
      ref.invalidate(studyStatusProvider);
      _code.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Çalışmaya katıldınız')));
      }
    } catch (e) {
      setState(() => _error = apiErrorMessage(e, fallback: 'İşlem yapılamadı. İnternet bağlantınızı kontrol edin.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çalışmadan ayrıl?'),
        content: const Text(
          'Uygulamayı kullanmaya devam edersiniz. Ayrıldığınız tarih çalışma ekibine iletilir. '
          'Daha önce toplanan verilerin kullanımı onam formunuzdaki koşullara göredir.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Ayrıl'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await DioClient.instance.post(ApiConstants.studyLeave);
      ref.invalidate(studyStatusProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, fallback: 'İşlem yapılamadı. İnternet bağlantınızı kontrol edin.'))));
      }
    }
  }

  String _date(dynamic s) {
    final d = DateTime.tryParse(s?.toString() ?? '')?.toLocal();
    return d == null ? '—' : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(studyStatusProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Araştırma katılımı', onBack: () => context.pop()),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  st.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => AppCard(child: Text(apiErrorMessage(e, fallback: 'İşlem yapılamadı. İnternet bağlantınızı kontrol edin.'), style: AppTextStyles.small)),
                    data: (s) {
                      final enrolled = s['enrolled'] == true;
                      final had = s['code'] != null;
                      if (enrolled) {
                        return AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                const Icon(Icons.verified_rounded, color: AppColors.green),
                                const SizedBox(width: 8),
                                Text('Çalışmaya katılıyorsunuz', style: AppTextStyles.bodyBold),
                              ]),
                              const SizedBox(height: 12),
                              Text('Takip numarası', style: AppTextStyles.caption),
                              Text(s['code'] as String,
                                  style: AppTextStyles.title.copyWith(fontSize: 22, letterSpacing: 1)),
                              const SizedBox(height: 8),
                              Text('${s['study_name']} · katılım ${_date(s['joined_at'])}',
                                  style: AppTextStyles.small.copyWith(color: AppColors.ink2)),
                              const SizedBox(height: 16),
                              TextButton.icon(
                                onPressed: _leave,
                                icon: const Icon(Icons.logout_rounded, color: AppColors.red, size: 18),
                                label: const Text('Çalışmadan ayrıl', style: TextStyle(color: AppColors.danger)),
                              ),
                            ],
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (had)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: AppCard(
                                child: Text(
                                  '${s['code']} numarasıyla katıldığınız çalışmadan ${_date(s['withdrawn_at'])} '
                                  'tarihinde ayrıldınız. Yeniden katılmak için numaranızı tekrar girebilirsiniz.',
                                  style: AppTextStyles.small,
                                ),
                              ),
                            ),
                          Text(
                            'Hekiminiz sizi bir araştırmaya dahil ettiyse size bir takip numarası verir. '
                            'Numarayı buraya girdiğinizde uygulamadaki kayıtlarınız çalışmayla eşleşir.',
                            style: AppTextStyles.small.copyWith(color: AppColors.ink2, height: 1.45),
                          ),
                          const SizedBox(height: 14),
                          AppTextField(
                            label: 'Takip numarası',
                            controller: _code,
                            hint: 'örn. NFS-012-K',
                            errorText: _error,
                          ),
                          const SizedBox(height: 14),
                          AppButton(
                            label: _busy ? 'Kontrol ediliyor…' : 'Çalışmaya katıl',
                            full: true,
                            onPressed: _busy ? null : _join,
                          ),
                        ],
                      );
                    },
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
