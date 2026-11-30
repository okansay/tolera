/// AİT alan modelleri — backend/app/schemas/ait.py ile birebir.
library;

DateTime? _dt(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();
DateTime? _d(dynamic v) => v == null ? null : DateTime.parse(v as String);
double? _f(dynamic v) => v == null ? null : (v as num).toDouble();
List<String> _ls(dynamic v) => v == null ? <String>[] : (v as List).cast<String>();

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String trDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

String trDateTime(DateTime d) =>
    '${trDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

const routeLabels = {
  'scit': 'Enjeksiyon (SCIT)',
  'slit_drops': 'Dil altı damla',
  'slit_tablet': 'Dil altı tablet',
};
const phaseLabels = {
  'buildup': 'Doz artırma',
  'maintenance': 'İdame',
  'completed': 'Tamamlandı',
  'stopped': 'Bırakıldı',
};
const protocolLabels = {
  'conventional': 'Konvansiyonel',
  'cluster': 'Cluster',
  'rush': 'Rush',
  'ultra_rush': 'Ultra-rush',
  'preseasonal': 'Mevsim öncesi',
  'coseasonal': 'Mevsim içi',
  'perennial': 'Tüm yıl',
};

class AitCourse {
  AitCourse(this.j);
  final Map<String, dynamic> j;

  String get id => j['id'] as String;
  String get allergenGroup => j['allergen_group'] as String;
  bool get isVenom => allergenGroup == 'venom';
  List<String> get allergens => _ls(j['allergens']);
  String get route => j['route'] as String;
  bool get isScit => route == 'scit';
  String? get productName => j['product_name'] as String?;
  String? get protocol => j['protocol'] as String?;
  String get phase => j['phase'] as String;
  DateTime get startDate => _d(j['start_date'])!;
  DateTime? get plannedEndDate => _d(j['planned_end_date']);
  int? get maintenanceIntervalDays => j['maintenance_interval_days'] as int?;
  String? get maintenanceDose => j['maintenance_dose'] as String?;
  String? get dailyTime => j['daily_time'] as String?;
  String? get prescriberName => j['prescriber_name'] as String?;
  String? get clinic => j['clinic'] as String?;
  double? get baselineTryptase => _f(j['baseline_tryptase']);
  bool? get hasAutoinjector => j['has_autoinjector'] as bool?;
  bool get hasAsthma => j['has_asthma'] as bool? ?? false;
  DateTime? get autoinjectorExpiry => _d(j['autoinjector_expiry']);
  int? get indexReactionGrade => j['index_reaction_grade'] as int?;
  String? get notes => j['notes'] as String?;
  bool get isActive => j['is_active'] as bool? ?? true;
  DateTime? get nextDoseDue => _dt(j['next_dose_due']);
  int? get daysOnTreatment => j['days_on_treatment'] as int?;
  double? get adherence30d => _f(j['adherence_30d']);

  String get title => productName?.isNotEmpty == true
      ? productName!
      : (isVenom ? 'Venom immünoterapisi' : 'Alerjen immünoterapisi');

  /// Planlanan sürenin yüzde kaçı tamamlandı
  double? get progress {
    final end = plannedEndDate;
    if (end == null) return null;
    final total = end.difference(startDate).inDays;
    if (total <= 0) return null;
    final done = DateTime.now().difference(startDate).inDays;
    return (done / total).clamp(0, 1).toDouble();
  }
}

class AitDose {
  AitDose(this.j);
  final Map<String, dynamic> j;
  String get id => j['id'] as String;
  String get courseId => j['course_id'] as String;
  DateTime? get takenAt => _dt(j['taken_at']);
  DateTime? get scheduledAt => _dt(j['scheduled_at']);
  String get status => j['status'] as String? ?? 'taken';
  String? get doseAmount => j['dose_amount'] as String?;
  String? get doseUnit => j['dose_unit'] as String?;
  String? get vial => j['vial'] as String?;
  String? get site => j['site'] as String?;
  String? get place => j['administered_at_place'] as String?;
  int? get observationMinutes => j['observation_minutes'] as int?;
  DateTime? get when => takenAt ?? scheduledAt;
}

class AitReaction {
  AitReaction(this.j);
  final Map<String, dynamic> j;
  String get id => j['id'] as String;
  DateTime get occurredAt => _dt(j['occurred_at'])!;
  String get category => j['category'] as String;
  List<String> get symptoms => _ls(j['symptoms']);
  int? get waoSystemic => j['wao_systemic_grade'] as int?;
  int? get waoSlit => j['wao_slit_grade'] as int?;
  int? get localSizeMm => j['local_size_mm'] as int?;
  String get urgency => j['urgency'] as String? ?? 'report';
  String? get grade1Subtype => j['grade1_subtype'] as String?;
  bool get confirmed => j['grade_confirmed_by_doctor'] as bool? ?? false;

  String get categoryLabel => const {
        'local_slit': 'Ağız içi lokal reaksiyon',
        'local_scit': 'Enjeksiyon yerinde reaksiyon',
        'large_local': 'Büyük lokal reaksiyon (>10 cm)',
        'systemic': 'Sistemik reaksiyon',
      }[category] ??
      category;

  String get gradeLabel {
    if (waoSystemic != null) return 'WAO derece ${grade1Subtype ?? waoSystemic}';
    if (waoSlit != null) return 'SLIT lokal derece $waoSlit';
    return '';
  }
}

class DiaryEntry {
  DiaryEntry(this.j);
  final Map<String, dynamic> j;
  DateTime get date => _d(j['entry_date'])!;
  int? sym(String k) => j[k] as int?;
  List<String> get meds => _ls(j['meds_used']);
  int? get vasGlobal => j['vas_global'] as int?;
  int? get vasNose => j['vas_nose'] as int?;
  int? get vasEyes => j['vas_eyes'] as int?;
  int? get vasAsthma => j['vas_asthma'] as int?;
  int? get vasWork => j['vas_work'] as int?;
  int? get asthmaSymptoms => j['asthma_symptoms'] as int?;
  bool? get nightAwakening => j['night_awakening'] as bool?;
  double? get dss => _f(j['dss']);
  int? get dms => j['dms'] as int?;
  double? get csms => _f(j['csms']);
  String? get notes => j['notes'] as String?;
}

class DiarySummary {
  DiarySummary(this.j);
  final Map<String, dynamic> j;
  int get days => j['days'] as int;
  int get entries => j['entries'] as int;
  double? get meanCsms => _f(j['mean_csms']);
  double? get meanDss => _f(j['mean_dss']);
  double? get meanDms => _f(j['mean_dms']);
  double? get meanVas => _f(j['mean_vas_global']);
  int get symptomFreeDays => j['symptom_free_days'] as int? ?? 0;
  int get rescueFreeDays => j['rescue_free_days'] as int? ?? 0;
  double? get meanTnss => _f(j['mean_tnss']);
  double? get meanToss => _f(j['mean_toss']);
  int get wellDays => j['well_days'] as int? ?? 0;
  int get vasUncontrolledDays => j['vas_uncontrolled_days'] as int? ?? 0;
  int get vasDays => j['vas_days'] as int? ?? 0;
}

class Instrument {
  Instrument(this.j);
  final Map<String, dynamic> j;
  String get code => j['code'] as String;
  String get name => j['name'] as String;
  String get shortName => j['short_name'] as String;
  int get nItems => j['n_items'] as int;
  int get scaleMin => j['scale_min'] as int;
  int get scaleMax => j['scale_max'] as int;
  String get recall => j['recall'] as String;
  bool get higherIsBetter => j['higher_is_better'] as bool;
  String get respondent => j['respondent'] as String;
  String get license => j['license'] as String;
  String get reference => j['reference'] as String;
  String? get turkishValidation => j['turkish_validation'] as String?;
  bool get available => j['available'] as bool? ?? false;
  String? get unavailableReason => j['unavailable_reason'] as String?;
  String? get title => j['title'] as String?;
  String? get instructions => j['instructions'] as String?;
  List<Map<String, dynamic>> get items =>
      ((j['items'] as List?) ?? const []).cast<Map<String, dynamic>>();
  List<Map<String, dynamic>> get options =>
      ((j['options'] as List?) ?? const []).cast<Map<String, dynamic>>();
  DateTime? get lastCompletedAt => _dt(j['last_completed_at']);
  String get frequency => j['frequency'] as String? ?? '';
  String get domain => j['domain'] as String? ?? 'qol';
  String get eaaciSource => j['eaaci_source'] as String? ?? '';
}

/// Ölçek takvimi kalemi (sunucu hesaplar).
class ScheduleItem {
  ScheduleItem(this.j);
  final Map<String, dynamic> j;
  String get code => j['code'] as String;
  String get name => j['name'] as String;
  String get shortName => j['short_name'] as String;
  String get domain => j['domain'] as String? ?? 'qol';
  bool get available => j['available'] as bool? ?? false;
  String get status => j['status'] as String;
  bool get isDue => status == 'due' || status == 'overdue';
  bool get isOverdue => status == 'overdue';
  DateTime get nextDue => DateTime.parse(j['next_due'] as String);
  DateTime? get lastCompleted => j['last_completed'] == null ? null : DateTime.parse(j['last_completed'] as String);
  String get frequency => j['frequency'] as String? ?? '';
}

const domainLabels = {
  'control': 'Hastalık kontrolü',
  'qol': 'Yaşam kalitesi',
  'asthma': 'Astım',
  'venom': 'Arı alerjisi',
  'psych': 'Ruhsal durum',
  'generic': 'Genel sağlık ve iş',
  'satisfaction': 'Tedavi memnuniyeti',
};

class QResponse {
  QResponse(this.j);
  final Map<String, dynamic> j;
  String get instrument => j['instrument'] as String;
  DateTime get at => _dt(j['administered_at'])!;
  Map<String, dynamic> get scores => (j['scores'] as Map).cast<String, dynamic>();
  double? get total => _f(scores['total']);
  String? get interpretation => scores['interpretation'] as String?;
}

class Sting {
  Sting(this.j);
  final Map<String, dynamic> j;
  String get id => j['id'] as String;
  DateTime get occurredAt => _dt(j['occurred_at'])!;
  String get insect => j['insect'] as String;
  String get reaction => j['reaction'] as String;
  int? get grade => j['wao_systemic_grade'] as int?;
  bool get autoinjectorUsed => j['autoinjector_used'] as bool? ?? false;
  bool get emergencyVisit => j['emergency_visit'] as bool? ?? false;

  String get insectLabel => const {
        'honeybee': 'Bal arısı',
        'wasp': 'Yaban arısı',
        'hornet': 'Eşek arısı',
        'unknown': 'Bilinmiyor',
      }[insect] ??
      insect;
  String get reactionLabel => const {
        'none': 'Reaksiyon olmadı',
        'local': 'Lokal (sokulan yerde)',
        'large_local': 'Büyük lokal (>10 cm)',
        'systemic': 'Sistemik',
      }[reaction] ??
      reaction;
}

class CodeLabel {
  CodeLabel(this.code, this.label, {this.grade, this.organ, this.level});
  final String code;
  final String label;
  final int? grade;
  final String? organ;
  final int? level;
}

class ReferenceData {
  ReferenceData(Map<String, dynamic> j)
      : aero = _cl((j['allergens'] as Map)['aero']),
        venom = _cl((j['allergens'] as Map)['venom']),
        meds = ((j['medications'] as List).cast<Map>())
            .map((m) => CodeLabel(m['code'] as String, m['label'] as String,
                level: m['dms_level'] as int?))
            .toList(),
        systemic = ((j['systemic_symptoms'] as List).cast<Map>())
            .map((m) => CodeLabel(m['code'] as String, m['label'] as String,
                grade: m['grade'] as int?, organ: m['organ'] as String?))
            .toList(),
        local = _cl(j['local_symptoms']),
        diarySymptoms = _cl(j['diary_symptoms']),
        scale = ((j['symptom_scale'] as List).cast<Map>())
            .map((m) => CodeLabel('${m['value']}', m['label'] as String))
            .toList();

  final List<CodeLabel> aero;
  final List<CodeLabel> venom;
  final List<CodeLabel> meds;
  final List<CodeLabel> systemic;
  final List<CodeLabel> local;
  final List<CodeLabel> diarySymptoms;
  final List<CodeLabel> scale;

  static List<CodeLabel> _cl(dynamic v) => ((v as List).cast<Map>())
      .map((m) => CodeLabel(m['code'] as String, m['label'] as String))
      .toList();

  String allergenLabel(String code) =>
      [...aero, ...venom].where((c) => c.code == code).map((c) => c.label).firstOrNull ?? code;

  String symptomLabel(String code) =>
      [...systemic, ...local].where((c) => c.code == code).map((c) => c.label).firstOrNull ??
      code;
}
