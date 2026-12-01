class ApiConstants {
  ApiConstants._();

  // Canlı API: https://ait.turkpediatri.com/api/v1
  // Yerel geliştirme: --dart-define=API_BASE_URL=http://10.0.2.2:8000
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://ait.turkpediatri.com',
  );

  static const String apiV1 = '$baseUrl/api/v1';

  // Auth
  static const String register = '$apiV1/auth/register';
  static const String login = '$apiV1/auth/login';
  static const String refresh = '$apiV1/auth/refresh';
  static const String authDemo = '$apiV1/auth/demo';
  static const String authMe = '$apiV1/auth/me';
  static const String demoEmail = 'demo@aitakip.app';

  // Profil
  static const String profile = '$apiV1/profile/';
  static const String children = '$apiV1/profile/children/';

  // AİT
  static const String courses = '$apiV1/courses/';
  static const String doses = '$apiV1/doses/';
  static const String reactions = '$apiV1/reactions/';
  static const String diary = '$apiV1/diary/';
  static const String diarySummary = '$apiV1/diary/summary';
  static const String stings = '$apiV1/stings/';
  static const String reference = '$apiV1/reference/';
  static const String qCatalog = '$apiV1/questionnaires/catalog';
  static const String qResponses = '$apiV1/questionnaires/responses';
  static const String qSchedule = '$apiV1/questionnaires/schedule';
  static const String clinical = '$apiV1/clinical/';
  static const String measurements = '$apiV1/measurements/';
  static const String timeline = '$apiV1/reports/timeline';

  // Semptomatik ilaçlar
  static const String medications = '$apiV1/medications/';
  static const String adherence = '$apiV1/medications/adherence/';
  static const String medLogs = '$apiV1/medications/logs/';

  // Çevre (polen)
  static const String envSummary = '$apiV1/environment/summary';

  // Hekime rapor
  static const String reportsSend = '$apiV1/reports/send';
  static const String reportsHistory = '$apiV1/reports/history';
  static const String reportsPreview = '$apiV1/reports/preview';

  // Araştırma
  static const String studyMe = '$apiV1/study/me';
  static const String studyJoin = '$apiV1/study/join';
  static const String studyLeave = '$apiV1/study/leave';

  // Bildirim
  static const String pushToken = '$apiV1/notifications/token';
}
