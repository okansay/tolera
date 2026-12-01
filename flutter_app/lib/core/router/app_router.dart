import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/models/ait.dart';
import '../../domain/models/medication.dart';
import '../../presentation/screens/ait/clinical_screen.dart';
import '../../presentation/screens/ait/education_screen.dart';
import '../../presentation/screens/ait/course_form_screen.dart';
import '../../presentation/screens/ait/diary_screen.dart';
import '../../presentation/screens/ait/dose_screen.dart';
import '../../presentation/screens/ait/questionnaires_screen.dart';
import '../../presentation/screens/ait/reaction_screen.dart';
import '../../presentation/screens/ait/sting_screen.dart';
import '../../presentation/screens/ait/treatment_screen.dart';
import '../../presentation/screens/ait/trends_screen.dart';
import '../../presentation/screens/auth/forgot_password_screen.dart';
import '../../presentation/screens/auth/login_screen.dart';
import '../../presentation/screens/auth/register_screen.dart';
import '../../presentation/screens/auth/reset_password_screen.dart';
import '../../presentation/screens/auth/splash_screen.dart';
import '../../presentation/screens/auth/download_screen.dart';
import '../../presentation/screens/auth/welcome_screen.dart';
import '../../presentation/screens/environment/environment_screen.dart';
import '../../presentation/screens/home/dashboard_screen.dart';
import '../../presentation/screens/home/home_shell.dart';
import '../../presentation/screens/medications/add_med_screen.dart';
import '../../presentation/screens/medications/adherence_screen.dart';
import '../../presentation/screens/medications/med_alarm_screen.dart';
import '../../presentation/screens/medications/meds_screen.dart';
import '../../presentation/screens/reports/send_doctor_screen.dart';
import '../../presentation/screens/reports/send_success_screen.dart';
import '../../presentation/screens/settings/more_screen.dart';
import '../../presentation/screens/settings/notifications_screen.dart';
import '../../presentation/screens/settings/profile_screen.dart';
import '../../presentation/screens/settings/references_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';
import '../../presentation/screens/settings/study_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (c, s) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (c, s) => const WelcomeScreen()),
      GoRoute(path: '/indir', builder: (c, s) => const DownloadScreen()),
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
          GoRoute(path: '/home/treatment', builder: (c, s) => const TreatmentScreen()),
          GoRoute(path: '/home/trends', builder: (c, s) => const TrendsScreen()),
          GoRoute(path: '/home/meds', builder: (c, s) => const MedsScreen()),
          GoRoute(path: '/home/more', builder: (c, s) => const MoreScreen()),
        ],
      ),

      // İmmünoterapi
      GoRoute(path: '/courses/new', builder: (c, s) => const CourseFormScreen()),
      GoRoute(path: '/courses/edit', builder: (c, s) => CourseFormScreen(existing: s.extra as AitCourse?)),
      GoRoute(path: '/courses/:id', builder: (c, s) => CourseDetailScreen(courseId: s.pathParameters['id']!)),
      GoRoute(path: '/dose', builder: (c, s) => DoseScreen(courseId: s.uri.queryParameters['course'])),
      GoRoute(path: '/diary', builder: (c, s) => const DiaryScreen()),
      GoRoute(path: '/reaction', builder: (c, s) => ReactionScreen(courseId: s.uri.queryParameters['course'])),
      GoRoute(path: '/reaction/result', builder: (c, s) => ReactionResultScreen(reaction: s.extra! as AitReaction)),
      GoRoute(path: '/stings', builder: (c, s) => const StingsScreen()),
      GoRoute(path: '/stings/new', builder: (c, s) => const StingFormScreen()),
      GoRoute(path: '/education', builder: (c, s) => const EducationScreen()),
      GoRoute(path: '/education/:code', builder: (c, s) => EducationTopicScreen(code: s.pathParameters['code']!)),
      GoRoute(path: '/clinical', builder: (c, s) => const ClinicalScreen()),
      GoRoute(path: '/measurements', builder: (c, s) => const MeasurementsScreen()),
      GoRoute(path: '/questionnaires', builder: (c, s) => const QuestionnairesScreen()),
      GoRoute(path: '/questionnaires/:code', builder: (c, s) => QuestionnaireFormScreen(code: s.pathParameters['code']!)),

      // Semptomatik ilaçlar
      GoRoute(path: '/medications/add', builder: (c, s) => const AddMedScreen()),
      GoRoute(path: '/medications/edit', builder: (c, s) => AddMedScreen(existing: s.extra as Medication?)),
      GoRoute(path: '/adherence', builder: (c, s) => const AdherenceScreen()),
      GoRoute(
        path: '/med-alarm',
        builder: (c, s) => MedAlarmScreen(
          medId: s.uri.queryParameters['med'] ?? '',
          hhmm: s.uri.queryParameters['t'] ?? '00:00',
          autoTaken: s.uri.queryParameters['action'] == 'taken',
        ),
      ),

      GoRoute(path: '/environment', builder: (c, s) => const EnvironmentScreen()),
      GoRoute(path: '/reports/send', builder: (c, s) => const SendDoctorScreen()),
      GoRoute(
        path: '/reports/success',
        builder: (c, s) {
          final x = s.extra is Map ? s.extra as Map : const {};
          return SendSuccessScreen(email: x['email'] as String?, range: x['range'] as String?);
        },
      ),
      GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
      GoRoute(path: '/settings/profile', builder: (c, s) => const ProfileScreen()),
      GoRoute(path: '/settings/notifications', builder: (c, s) => const NotificationsScreen()),
      GoRoute(path: '/references', builder: (c, s) => const ReferencesScreen()),
      GoRoute(path: '/settings/study', builder: (c, s) => const StudyScreen()),
    ],
  );
});
