// AİT ekranlarını sahte verilerle telefon boyutunda çizer; taşma/hata olursa
// test başarısız olur. SCREENSHOTS=1 ile çalıştırılırsa build/screens/*.png yazar.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tolera/core/theme/app_theme.dart';
import 'package:tolera/domain/models/ait.dart';
import 'package:tolera/domain/providers/ait_provider.dart';
import 'package:tolera/domain/providers/environment_provider.dart';
import 'package:tolera/domain/providers/medications_provider.dart';
import 'package:tolera/domain/providers/profile_provider.dart';
import 'package:tolera/domain/providers/children_provider.dart';
import 'package:tolera/presentation/screens/ait/diary_screen.dart';
import 'package:tolera/presentation/screens/ait/dose_screen.dart';
import 'package:tolera/presentation/screens/ait/questionnaires_screen.dart';
import 'package:tolera/presentation/screens/ait/reaction_screen.dart';
import 'package:tolera/presentation/screens/ait/treatment_screen.dart';
import 'package:tolera/presentation/screens/ait/trends_screen.dart';
import 'package:tolera/presentation/screens/home/dashboard_screen.dart';
import 'package:tolera/presentation/screens/ait/clinical_screen.dart';
import 'package:tolera/presentation/screens/ait/education_screen.dart';

final _now = DateTime.now();
String _d(int ago) => isoDate(_now.subtract(Duration(days: ago)));

final _ref = ReferenceData({
  'allergens': {
    'aero': [
      {'code': 'd_pteronyssinus', 'label': 'Ev tozu akarı (D. pteronyssinus)'},
      {'code': 'grass_pollen', 'label': 'Çayır polenleri'},
    ],
    'venom': [
      {'code': 'apis_mellifera', 'label': 'Bal arısı (Apis mellifera)'},
    ],
  },
  'medications': [
    {'code': 'oral_ah', 'label': 'Ağızdan antihistaminik', 'dms_level': 1},
    {'code': 'incs', 'label': 'Burun spreyi kortizon', 'dms_level': 2},
    {'code': 'ocs', 'label': 'Ağızdan kortizon', 'dms_level': 3},
    {'code': 'saba', 'label': 'Kurtarıcı astım ilacı', 'dms_level': 0},
  ],
  'systemic_symptoms': [
    {'code': 'hives_limited', 'grade': 1, 'organ': 'skin', 'label': 'Az sayıda / sınırlı kurdeşen'},
    {'code': 'urticaria_widespread', 'grade': 2, 'organ': 'skin', 'label': 'Yaygın kurdeşen'},
    {'code': 'wheeze_sob', 'grade': 3, 'organ': 'lower_resp', 'label': 'Hışıltı / nefes darlığı (ilk tedaviye yanıt veren)'},
    {'code': 'hypotension', 'grade': 4, 'organ': 'cardiovascular', 'label': 'Tansiyon düşüklüğü / bayılma / yığılma'},
  ],
  'local_symptoms': [
    {'code': 'oral_itch', 'label': 'Ağız içi / dil altı kaşıntı'},
    {'code': 'injection_swelling', 'label': 'Enjeksiyon yerinde şişlik'},
    {'code': 'injection_itch', 'label': 'Enjeksiyon yerinde kaşıntı'},
    {'code': 'injection_redness', 'label': 'Enjeksiyon yerinde kızarıklık'},
    {'code': 'injection_pain', 'label': 'Enjeksiyon yerinde ağrı'},
    {'code': 'nausea_local', 'label': 'Bulantı (SLIT sonrası)'},
  ],
  'diary_symptoms': [
    {'code': 'nasal_obstruction', 'label': 'Burun tıkanıklığı'},
    {'code': 'rhinorrhea', 'label': 'Burun akıntısı'},
    {'code': 'sneezing', 'label': 'Hapşırma'},
    {'code': 'nasal_itching', 'label': 'Burun kaşıntısı'},
    {'code': 'ocular_itching', 'label': 'Gözde kaşıntı / kızarıklık'},
    {'code': 'ocular_watering', 'label': 'Gözde sulanma'},
  ],
  'symptom_scale': [
    {'value': 0, 'label': 'Yok'},
  ],
  'large_local_threshold_mm': 100,
  'skip_reasons': [
    {'code': 'forgot', 'label': 'Unuttum'}, {'code': 'travel', 'label': 'Seyahat / tatil'},
    {'code': 'child_refused', 'label': 'Çocuk istemedi'}, {'code': 'financial', 'label': 'Ekonomik neden'},
  ],
  'pause_reasons': [
    {'code': 'illness', 'label': 'Ateşli hastalık / enfeksiyon'}, {'code': 'travel', 'label': 'Seyahat / tatil'},
  ],
  'local_size_classes': [
    {'code': 'none', 'label': 'Yok'}, {'code': 'lt_2_5', 'label': '< 2,5 cm'},
    {'code': '2_5_to_10', 'label': '2,5–10 cm'}, {'code': 'gt_10', 'label': '> 10 cm (büyük lokal)'},
  ],
  'measurement_kinds': [
    {'code': 'fev1_pct', 'label': 'FEV1 (% beklenen)', 'unit': '%'}, {'code': 'feno', 'label': 'FeNO', 'unit': 'ppb'},
    {'code': 'pef', 'label': 'PEF (zirve akım)', 'unit': 'L/dk'},
  ],
});

final _courses = [
  AitCourse({
    'id': 'c1', 'allergen_group': 'aero', 'allergens': ['d_pteronyssinus'], 'route': 'slit_drops',
    'product_name': 'Örnek akar damlası', 'protocol': 'perennial', 'phase': 'maintenance',
    'start_date': _d(200), 'planned_end_date': isoDate(_now.add(const Duration(days: 900))),
    'is_active': true, 'created_at': _now.toIso8601String(), 'adherence_30d': 76.7, 'days_on_treatment': 200,
    'adherence_90d': 81.0, 'first_dose_date': _d(200), 'maintenance_dose': '4 damla', 'daily_time': '08:00',
    'usual_time': '08:20', 'doses_taken_30d': 23, 'doses_missed_30d': 4, 'days_unrecorded_30d': 3,
    'skip_reasons_30d': {'forgot': 2, 'travel': 1}, 'self_reported_adherence_4w': 78.6,
    'self_reported_reasons': {'forgot': 1, 'child_refused': 1}, 'last_dose_at': _now.toIso8601String(),
    'reaction_counts': {'oral_local': 3, 'gi_local': 1, 'systemic': 0, 'injection_local': 0, 'large_local': 0},
    'last_reaction': {'at': _now.subtract(const Duration(days: 9)).toIso8601String(), 'category': 'local_slit', 'wao_slit_grade': 1},
    'asthma_control': {'instrument': 'gina_control', 'at': _now.toIso8601String(), 'interpretation': 'Kısmen kontrollü', 'total': 1},
    'active_pause': {'id': 'p1', 'start_date': _d(3), 'reason': 'illness', 'planned_end_date': null},
    'pauses': [
      {'id': 'p1', 'start_date': _d(3), 'end_date': null, 'reason': 'illness', 'decided_by': 'doctor', 'note': null, 'resume_note': null, 'days': 4},
      {'id': 'p0', 'start_date': _d(90), 'end_date': _d(80), 'reason': 'travel', 'decided_by': 'patient', 'note': null, 'resume_note': 'aynı dozdan', 'days': 11},
    ],
  }),
  AitCourse({
    'id': 'c2', 'allergen_group': 'venom', 'allergens': ['apis_mellifera'], 'route': 'scit',
    'product_name': 'Örnek arı venomu', 'protocol': 'cluster', 'phase': 'buildup',
    'start_date': _d(20), 'planned_end_date': isoDate(_now.add(const Duration(days: 1800))),
    'is_active': true, 'created_at': _now.toIso8601String(), 'next_dose_due': _now.add(const Duration(days: 6)).toIso8601String(),
    'has_autoinjector': true, 'autoinjector_expiry': isoDate(_now.add(const Duration(days: 12))),
    'baseline_tryptase': 4.1, 'index_reaction_grade': 3, 'maintenance_interval_days': 28, 'maintenance_dose': '100 µg',
    'last_dose_at': _now.subtract(const Duration(days: 22)).toIso8601String(), 'last_dose_amount': '100 µg',
    'last_site': 'left_arm', 'suggested_site': 'right_arm', 'on_time_pct': 83.0, 'late_injections_12m': 1,
    'reaction_counts': {'injection_local': 2, 'large_local': 1, 'systemic': 0, 'oral_local': 0, 'gi_local': 0},
    'last_reaction': {'at': _now.subtract(const Duration(days: 22)).toIso8601String(), 'category': 'large_local'},
  }),
];

final _diary = [
  for (var i = 0; i < 25; i += 1)
    if (i % 4 != 3)
      DiaryEntry({
        'entry_date': _d(i), 'nasal_obstruction': i % 3, 'rhinorrhea': 1, 'sneezing': i % 2,
        'nasal_itching': 1, 'ocular_itching': 0, 'ocular_watering': i % 2, 'meds_used': i % 5 == 0 ? ['incs'] : ['oral_ah'],
        'vas_global': 20 + (i * 3) % 50, 'dss': ((i % 3) + 1 + (i % 2) + 1 + (i % 2)) / 6,
        'dms': i % 5 == 0 ? 2 : 1, 'csms': ((i % 3) + 1 + (i % 2) + 1 + (i % 2)) / 6 + (i % 5 == 0 ? 2 : 1),
      }),
];

List<Override> _overrides() => [
      referenceProvider.overrideWith((ref) async => _ref),
      coursesProvider.overrideWith((ref) async => _courses),
      dosesProvider.overrideWith((ref, id) async => [
            AitDose({'id': 'd1', 'course_id': 'c1', 'taken_at': _now.toIso8601String(), 'status': 'taken'}),
          ]),
      diaryProvider.overrideWith((ref, days) async => _diary),
      diarySummaryProvider.overrideWith((ref, days) async => DiarySummary({
            'days': days, 'entries': 19, 'mean_csms': 1.62, 'mean_dss': 0.7, 'mean_dms': 1.1,
            'mean_vas_global': 35.0, 'symptom_free_days': 2, 'rescue_free_days': 0,
            'mean_tnss': 3.4, 'mean_toss': 1.2, 'well_days': 3, 'vas_uncontrolled_days': 4, 'vas_days': 19,
          })),
      questionnaireScheduleProvider.overrideWith((ref) async => [
            ScheduleItem({'code': 'aai_readiness', 'name': 'Acil durum hazırlığı', 'short_name': 'Acil hazırlık',
              'domain': 'venom', 'available': true, 'status': 'due', 'next_due': _d(20), 'last_completed': null,
              'interval_days': 90, 'frequency': 'başlangıçta, sonra 3 ayda bir', 'recall': 'son 1 ay'}),
            ScheduleItem({'code': 'ait_global', 'name': 'Genel fayda', 'short_name': 'Genel fayda',
              'domain': 'satisfaction', 'available': true, 'status': 'upcoming', 'next_due': isoDate(_now.add(const Duration(days: 70))),
              'last_completed': null, 'interval_days': 90, 'frequency': '3. aydan itibaren 3 ayda bir', 'recall': '—'}),
            ScheduleItem({'code': 'vqlq', 'name': 'VQLQ', 'short_name': 'VQLQ', 'domain': 'venom', 'available': false,
              'status': 'not_available', 'next_due': _d(20), 'last_completed': null, 'interval_days': 365,
              'frequency': 'başlangıçta, sonra yılda bir', 'recall': 'genel'}),
          ]),
      todayDiaryProvider.overrideWith((ref) async => null),
      reactionsProvider.overrideWith((ref) async => [
            AitReaction({'id': 'r1', 'occurred_at': _now.toIso8601String(), 'category': 'systemic',
              'symptoms': ['urticaria_widespread'], 'wao_systemic_grade': 2, 'urgency': 'action_plan'}),
          ]),
      catalogProvider.overrideWith((ref) async => [
            Instrument({'code': 'aai_readiness', 'name': 'Acil durum hazırlığı (otoenjektör ve eylem planı)', 'short_name': 'Acil hazırlık',
              'n_items': 5, 'scale_min': 0, 'scale_max': 1, 'recall': 'son 1 ay', 'higher_is_better': true, 'domain': 'venom',
              'frequency': 'başlangıçta, sonra 3 ayda bir', 'respondent': 'self', 'license': 'free', 'reference': '—', 'available': true}),
            Instrument({'code': 'ait_global', 'name': 'Tedaviden genel fayda algısı', 'short_name': 'Genel fayda', 'domain': 'satisfaction',
              'frequency': '3. aydan itibaren 3 ayda bir',
              'n_items': 2, 'scale_min': 0, 'scale_max': 10, 'recall': '—', 'higher_is_better': true,
              'respondent': 'self', 'license': 'free', 'reference': '—', 'available': true}),
            Instrument({'code': 'vqlq', 'name': 'Vespid (Arı) Alerjisi Yaşam Kalitesi Anketi', 'short_name': 'VQLQ',
              'n_items': 14, 'scale_min': 1, 'scale_max': 7, 'recall': '—', 'higher_is_better': false,
              'respondent': 'self', 'license': 'permission_required', 'reference': '—', 'available': false,
              'unavailable_reason': 'Lisans/izin ve geçerli Türkçe form bekleniyor'}),
          ]),
      profileProvider.overrideWith((ref) async => UserProfile(firstName: 'Ayşe', lastName: 'Demir', consentVersion: '2026-11-30')),
      environmentProvider.overrideWith((ref, loc) async => null),
      medicationsProvider.overrideWith((ref) async => []),
      todayMedLogsProvider.overrideWith((ref) async => <String>{}),
      childrenProvider.overrideWith((ref) async => []),
      clinicalProvider.overrideWith((ref) async => ClinicalProfile({
            'age_years': 11, 'diagnoses': ['allergic_rhinitis', 'asthma', 'atopic_dermatitis'], 'weight_kg': 38.5,
            'height_cm': 145, 'bmi': 18.3, 'anthropometry_date': _d(5)})),
      measurementsProvider.overrideWith((ref) async => [
            Measurement({'id': 'm1', 'measured_on': _d(30), 'kind': 'fev1_pct', 'value': 86, 'source': 'clinic'}),
            Measurement({'id': 'm2', 'measured_on': _d(30), 'kind': 'feno', 'value': 34, 'source': 'clinic'}),
          ]),
      timelineProvider.overrideWith((ref, months) async => [
            for (var i = 0; i < months; i++)
              TimelineMonth({
                'month': '20${(26 - (months - 1 - i) ~/ 12)}-${((10 - (months - 1 - i)) % 12 + 1).toString().padLeft(2, '0')}',
                'doses': 20 + i % 5, 'csms': 2.5 - i * 0.15, 'dms': 1.6 - i * 0.1,
                'reliever_puffs': i % 3 == 0 ? 6 : 2, 'asthma_control': i % 2 == 0 ? {'instrument': 'act', 'value': 17 + i} : null,
                'fev1_pct': i % 4 == 0 ? 82.0 + i : null, 'feno': i % 4 == 0 ? 40.0 - i : null, 'systemic': i == 2 ? 1 : 0,
              }),
          ]),
      educationVideosProvider.overrideWith((ref) async => {
            'autoinjector': {'url': 'https://example.org/v', 'title': 'Otoenjektör kullanımı (2 dk)', 'source': 'AiTakip'},
          }),
      instrumentProvider.overrideWith((ref, code) async => Instrument({
            'code': 'gina_control', 'name': 'GINA astım semptom kontrolü', 'short_name': 'GINA kontrol', 'n_items': 4,
            'scale_min': 0, 'scale_max': 1, 'recall': 'son 4 hafta', 'higher_is_better': false, 'respondent': 'self',
            'license': 'free', 'reference': 'GINA', 'available': true, 'title': 'GINA astım semptom kontrolü',
            'items': [
              {'id': 'day', 'text': 'Son 4 haftada gündüz belirtiler haftada 2 kereden fazla oldu mu?',
                'options': [{'value': 0, 'label': 'Hayır'}, {'value': 1, 'label': 'Evet'}]},
              {'id': 'hours', 'text': 'Kaç saat işe gidemedin?', 'type': 'number', 'min': 0, 'max': 168, 'unit': 'saat'},
              {'id': 'vas', 'text': 'Bugünkü sağlık durumun (0–100)', 'min': 0, 'max': 100, 'min_label': 'en kötü', 'max_label': 'en iyi'},
              {'id': 'cond', 'text': 'Koşullu madde (görünmemeli)', 'show_if': {'day': 1}, 'options': [{'value': 0, 'label': 'Hayır'}]},
            ],
          })),
    ];

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final l = FontLoader(family);
    for (final p in paths) {
      final f = File(p);
      if (f.existsSync()) l.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await l.load();
  }

  await load('PlusJakartaSans', [
    'assets/fonts/PlusJakartaSans-Regular.ttf', 'assets/fonts/PlusJakartaSans-Medium.ttf',
    'assets/fonts/PlusJakartaSans-SemiBold.ttf', 'assets/fonts/PlusJakartaSans-Bold.ttf',
    'assets/fonts/PlusJakartaSans-ExtraBold.ttf',
  ]);
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await load('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
}

Future<void> _shot(WidgetTester t, String name) async {
  if (Platform.environment['SCREENSHOTS'] != '1') return;
  final ro = t.binding.renderViews.first.child!;
  final boundary = ro is RenderRepaintBoundary ? ro : null;
  final layer = boundary?.debugLayer ?? t.binding.renderViews.first.debugLayer!;
  await t.runAsync(() async {
    final img = await (layer as OffsetLayer).toImage(Offset.zero & t.view.physicalSize, pixelRatio: 1);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/screens').createSync(recursive: true);
    File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadFonts();
  });

  final screens = <String, Widget Function()>{
    'dashboard': () => const Scaffold(body: DashboardScreen()),
    'treatment': () => const TreatmentScreen(),
    'course_detail': () => const CourseDetailScreen(courseId: 'c2'),
    'dose_slit': () => const DoseScreen(courseId: 'c1'),
    'dose_scit': () => const DoseScreen(courseId: 'c2'),
    'diary': () => const DiaryScreen(),
    'reaction': () => const ReactionScreen(courseId: 'c2'),
    'reaction_result': () => ReactionResultScreen(
        reaction: AitReaction({'id': 'r', 'occurred_at': _now.toIso8601String(), 'category': 'systemic',
          'symptoms': ['wheeze_sob'], 'wao_systemic_grade': 3, 'urgency': 'emergency'})),
    'trends': () => const TrendsScreen(),
    'questionnaires': () => const QuestionnairesScreen(),
    'questionnaire_form': () => const QuestionnaireFormScreen(code: 'gina_control'),
    'course_slit': () => const CourseDetailScreen(courseId: 'c1'),
    'reaction_scit': () => const ReactionScreen(courseId: 'c2'),
    'reaction_slit': () => const ReactionScreen(courseId: 'c1'),
    'reaction_any': () => const ReactionScreen(),
    'clinical': () => const ClinicalScreen(),
    'measurements': () => const MeasurementsScreen(),
    'education': () => const EducationScreen(),
    'education_autoinjector': () => const EducationTopicScreen(code: 'autoinjector'),
    'education_plan': () => const EducationTopicScreen(code: 'plan_anaphylaxis'),
  };

  for (final e in screens.entries) {
    testWidgets('ekran: ${e.key}', (t) async {
      // STORE=1: iPhone 6.9" (430x932 pt @3x = 1290x2796 px) mağaza görüntüsü
      final store = Platform.environment['STORE'] == '1';
      t.view.physicalSize = store ? const Size(1290, 2796) : const Size(390, 844);
      t.view.devicePixelRatio = store ? 3 : 1;
      addTearDown(t.view.reset);
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (c, s) => e.value()),
        GoRoute(path: '/:rest(.*)', builder: (c, s) => const SizedBox()),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: _overrides(),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          routerConfig: router,
          locale: const Locale('tr'),
          supportedLocales: const [Locale('tr')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
        ),
      ));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 500));
      await _shot(t, e.key);
      expect(t.takeException(), isNull);
    });
  }
}
