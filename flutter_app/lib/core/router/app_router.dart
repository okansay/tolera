import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/models/act_score.dart';
import '../../domain/models/aqlq_score.dart';
import '../../domain/models/medication.dart';
import '../../presentation/screens/action_plan/action_plan_screen.dart';
import '../../presentation/screens/aqlq/aqlq_form_screen.dart';
import '../../presentation/screens/aqlq/aqlq_result_screen.dart';
import '../../presentation/screens/auth/forgot_password_screen.dart';
import '../../presentation/screens/auth/login_screen.dart';
import '../../presentation/screens/auth/register_screen.dart';
import '../../presentation/screens/auth/reset_password_screen.dart';
import '../../presentation/screens/auth/splash_screen.dart';
import '../../presentation/screens/auth/welcome_screen.dart';
import '../../presentation/screens/exercise/exercise_consent_screen.dart';
import '../../presentation/screens/exercise/exercise_done_screen.dart';
import '../../presentation/screens/exercise/exercise_history_screen.dart';
import '../../presentation/screens/exercise/exercise_player_screen.dart';
import '../../presentation/screens/exercise/exercise_program_screen.dart';
import '../../presentation/screens/exercise/exercise_safety_screen.dart';
import '../../presentation/screens/environment/environment_screen.dart';
import '../../presentation/screens/home/dashboard_screen.dart';
import '../../presentation/screens/home/home_shell.dart';
import '../../presentation/screens/medications/med_alarm_screen.dart';
import '../../presentation/screens/auth/onboarding_meds_screen.dart';
import '../../presentation/screens/medications/add_med_screen.dart';
import '../../presentation/screens/medications/adherence_screen.dart';
import '../../presentation/screens/medications/meds_screen.dart';
import '../../presentation/screens/peak_flow/peak_flow_entry_screen.dart';
import '../../presentation/screens/peak_flow/peak_flow_history_screen.dart';
import '../../presentation/screens/reports/send_doctor_screen.dart';
import '../../presentation/screens/reports/send_success_screen.dart';
import '../../presentation/screens/scoring/act_form_screen.dart';
import '../../presentation/screens/scoring/act_result_screen.dart';
import '../../presentation/screens/settings/more_screen.dart';
import '../../presentation/screens/settings/notifications_screen.dart';
import '../../presentation/screens/settings/profile_screen.dart';
import '../../presentation/screens/settings/references_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';
import '../../presentation/screens/settings/study_screen.dart';
import '../../presentation/screens/symptoms/symptom_entry_screen.dart';
import '../../presentation/screens/symptoms/symptom_history_screen.dart';
import '../../presentation/screens/trends/trends_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (c, s) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (c, s) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
      GoRoute(path: '/register', builder: (c, s) => const RegisterScreen()),
      GoRoute(path: '/forgot-password', builder: (c, s) => const ForgotPasswordScreen()),
      GoRoute(
        // Reached from email link: /auth/reset-password?token=XXX
        path: '/auth/reset-password',
        builder: (c, s) {
          final token = s.uri.queryParameters['token'] ?? '';
          if (token.isEmpty) {
            // No token → bounce to login
            return const LoginScreen();
          }
          return ResetPasswordScreen(token: token);
        },
      ),

      ShellRoute(
        builder: (context, state, child) =>
            HomeShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/home', redirect: (_, __) => '/home/dashboard'),
          GoRoute(path: '/home/dashboard', builder: (c, s) => const DashboardScreen()),
          GoRoute(path: '/home/meds', builder: (c, s) => const MedsScreen()),
          GoRoute(path: '/home/symptoms', builder: (c, s) => const SymptomHistoryScreen()),
          GoRoute(path: '/home/trends', builder: (c, s) => const TrendsScreen()),
          GoRoute(path: '/home/more', builder: (c, s) => const MoreScreen()),
        ],
      ),

      // Phase 1
      GoRoute(path: '/medications/add', builder: (c, s) => const AddMedScreen()),
      GoRoute(
        // Edit screen reuses AddMedScreen but with the existing medication
        // passed via GoRouter `extra` (no need for an id-by-URL lookup).
        path: '/medications/edit',
        builder: (c, s) => AddMedScreen(existing: s.extra as Medication?),
      ),
      GoRoute(path: '/adherence', builder: (c, s) => const AdherenceScreen()),
      GoRoute(
        path: '/med-alarm',
        builder: (c, s) => MedAlarmScreen(
          medId: s.uri.queryParameters['med'] ?? '',
          hhmm: s.uri.queryParameters['t'] ?? '00:00',
          autoTaken: s.uri.queryParameters['action'] == 'taken',
        ),
      ),
      GoRoute(path: '/onboarding/meds', builder: (c, s) => const OnboardingMedsScreen()),
      GoRoute(path: '/act', builder: (c, s) => const ActFormScreen()),
      GoRoute(
        path: '/act/result',
        builder: (c, s) => ActResultScreen(score: s.extra! as ActScore),
      ),

      // Phase 2
      GoRoute(path: '/symptoms/entry', builder: (c, s) => const SymptomEntryScreen()),
      GoRoute(path: '/peakflow/entry', builder: (c, s) => const PeakFlowEntryScreen()),
      GoRoute(path: '/peakflow/history', builder: (c, s) => const PeakFlowHistoryScreen()),
      GoRoute(path: '/environment', builder: (c, s) => const EnvironmentScreen()),
      GoRoute(path: '/reports/send', builder: (c, s) => const SendDoctorScreen()),
      GoRoute(
        path: '/reports/success',
        builder: (c, s) {
          final x = s.extra is Map ? s.extra as Map : const {};
          return SendSuccessScreen(email: x['email'] as String?, range: x['range'] as String?);
        },
      ),

      // Phase 3
      GoRoute(path: '/aqlq', builder: (c, s) => const AqlqFormScreen()),
      GoRoute(
        path: '/aqlq/result',
        builder: (c, s) => AqlqResultScreen(score: s.extra! as AqlqScore),
      ),
      // Nefes ve göğüs mobilitesi egzersiz programı (sıralı, günlük).
      // Eski /breathing bağlantıları yeni programa yönlenir.
      GoRoute(path: '/breathing', redirect: (_, __) => '/exercise'),
      GoRoute(path: '/breathing/player/:type', redirect: (_, __) => '/exercise'),
      GoRoute(path: '/breathing/schedules', redirect: (_, __) => '/exercise'),
      GoRoute(path: '/exercise', builder: (c, s) => const ExerciseProgramScreen()),
      GoRoute(
        path: '/exercise/step/:n',
        builder: (c, s) {
          final n = int.tryParse(s.pathParameters['n'] ?? '') ?? 1;
          return ExercisePlayerScreen(number: n.clamp(1, 7));
        },
      ),
      GoRoute(path: '/exercise/history', builder: (c, s) => const ExerciseHistoryScreen()),
      GoRoute(path: '/exercise/done', builder: (c, s) => const ExerciseDoneScreen()),
      GoRoute(path: '/exercise/consent', builder: (c, s) => const ExerciseConsentScreen()),
      GoRoute(path: '/exercise/check', builder: (c, s) => const ExerciseSafetyScreen()),
      GoRoute(path: '/action-plan', builder: (c, s) => const ActionPlanScreen()),
      GoRoute(path: '/action-plan/edit', redirect: (_, __) => '/action-plan'),
      GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
      GoRoute(path: '/settings/profile', builder: (c, s) => const ProfileScreen()),
      GoRoute(path: '/settings/notifications', builder: (c, s) => const NotificationsScreen()),
      GoRoute(path: '/references', builder: (c, s) => const ReferencesScreen()),
      GoRoute(path: '/settings/study', builder: (c, s) => const StudyScreen()),
    ],
  );
});
