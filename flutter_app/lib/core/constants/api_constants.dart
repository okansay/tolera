class ApiConstants {
  ApiConstants._();

  // Canlı API, ana alan adı üzerinde servis edilir: https://astim.net/api/v1
  // (api.astim.net için ayrı bir vhost/sertifika YOK — o adres yanıt vermez).
  // Varsayılan canlı sunucudur; böylece --dart-define unutulan bir derleme
  // emülatör adresine (10.0.2.2) bağlanıp "Kayıt başarısız" vermez.
  // Yerel geliştirme: --dart-define=API_BASE_URL=http://10.0.2.2:8000
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://astim.net',
  );

  static const String apiV1 = '$baseUrl/api/v1';

  // Auth
  static const String register = '$apiV1/auth/register';
  static const String login = '$apiV1/auth/login';
  static const String refresh = '$apiV1/auth/refresh';

  // Profile
  static const String profile = '$apiV1/profile/';

  // Medications
  static const String medications = '$apiV1/medications/';
  static const String adherence = '$apiV1/medications/adherence/';
  static const String medLogs = '$apiV1/medications/logs/';

  // Scores
  static const String submitAct = '$apiV1/scores/act';
  static const String submitAcq = '$apiV1/scores/acq';
  static const String scores = '$apiV1/scores/';
  static const String scoresLatest = '$apiV1/scores/latest';
  static const String scoresTrend = '$apiV1/scores/trend';

  // Symptoms (Phase 2)
  static const String symptoms = '$apiV1/symptoms/';
  static const String symptomsToday = '$apiV1/symptoms/today';
  static const String symptomsTriggers = '$apiV1/symptoms/triggers';
  static const String symptomsHeatmap = '$apiV1/symptoms/heatmap';

  // Peak Flow (Phase 2)
  static const String peakflow = '$apiV1/peakflow/';
  static const String peakflowLatest = '$apiV1/peakflow/latest';
  static const String peakflowPersonalBest = '$apiV1/peakflow/personal-best';

  // Environment (Phase 2)
  static const String envSummary = '$apiV1/environment/summary';

  // Reports (Phase 2)
  static const String reportsSend = '$apiV1/reports/send';
  static const String reportsHistory = '$apiV1/reports/history';
  static const String reportsPreview = '$apiV1/reports/preview';

  // AQLQ (Phase 3)
  static const String aqlq = '$apiV1/aqlq/';
  static const String aqlqLatest = '$apiV1/aqlq/latest';


  // Egzersiz programı (sıralı, günlük)
  static const String exerciseSessions = '$apiV1/exercise/sessions';
  static const String exerciseStats = '$apiV1/exercise/stats';

  // Action Plan (Phase 3)
  static const String actionPlan = '$apiV1/actionplan/';
  static const String studyMe = '$apiV1/study/me';
  static const String studyJoin = '$apiV1/study/join';
  static const String studyLeave = '$apiV1/study/leave';
  static const String currentZone = '$apiV1/actionplan/current-zone';

  // Children (Phase 3)
  static const String children = '$apiV1/profile/children/';

  // Notifications
  static const String pushToken = '$apiV1/notifications/token';
}
