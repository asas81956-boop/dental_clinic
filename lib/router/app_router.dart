import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/verify_reset_code_screen.dart';
import '../screens/home/splash_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/patients/patients_screen.dart';
import '../screens/patients/patient_details_screen.dart';
import '../screens/appointments/appointments_screen.dart';
import '../screens/appointments/appointments_history_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/medical_files/medical_files_screen.dart';
import '../screens/ai/ai_hub_screen.dart';
import '../screens/ai/xray_analysis_screen.dart';
import '../screens/ai/treatment_planner_screen.dart';
import '../screens/ai/dental_chatbot_screen.dart';
import '../screens/billing/unified_billing_screen.dart';
import '../screens/shell/main_shell.dart';
import '../views/admin/admin_control_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _GoRouterRefreshStream(
      Supabase.instance.client.auth.onAuthStateChange,
    ),
    redirect: (context, state) {
      final session = Supabase.instance.client.auth.currentSession;
      final isLoggedIn = session != null;

      // ⭐️⭐️⭐️ استبدلنا /reset-password بـ /verify-reset-code
      final isAuthRoute = [
        '/login',
        '/signup',
        '/forgot-password',
        '/verify-reset-code',
        '/splash',
      ].contains(state.matchedLocation);

      // ⭐️⭐️⭐️ إذا الرابط verify-reset-code، ما نعمل redirect أبداً
      if (state.matchedLocation == '/verify-reset-code') {
        return null;
      }

      // مسجل دخول
      if (isLoggedIn) {
        final authState = ref.read(authStateProvider);

        if (authState.isLoading) return null;

        final appUser = authState.valueOrNull;

        if (appUser == null && !isAuthRoute) {
          Supabase.instance.client.auth.signOut();
          return '/login';
        }

        if (appUser != null && isAuthRoute) {
          return '/';
        }
      }

      // مو مسجل دخول
      if (!isLoggedIn && !isAuthRoute) {
        return '/login';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        name: 'splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        name: 'signup',
        builder: (_, __) => const SignupScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        name: 'forgot-password',
        builder: (_, __) => const ForgotPasswordScreen(),
      ),
      // ⭐️⭐️⭐️ الروت الجديد بدل reset-password القديم
      GoRoute(
        path: '/verify-reset-code',
        name: 'verify-reset-code',
        builder: (context, state) {
          final email = state.extra as String? ?? '';
          return VerifyResetCodeScreen(email: email);
        },
      ),
      ShellRoute(
        builder: (_, __, child) => MainShell(child: child),
        routes: [
          GoRoute(
              path: '/', name: 'home', builder: (_, __) => const HomeScreen()),
          GoRoute(
              path: '/patients',
              name: 'patients',
              builder: (_, __) => const PatientsScreen()),
          GoRoute(
              path: '/settings',
              name: 'settings',
              builder: (_, __) => const SettingsScreen()),
          GoRoute(
              path: '/reports',
              name: 'reports',
              builder: (_, __) => const ReportsScreen()),
          GoRoute(
              path: '/medical-files',
              name: 'medical-files',
              builder: (_, __) => const MedicalFilesScreen()),
          GoRoute(
              path: '/patients/details',
              name: 'patient-details',
              builder: (_, state) {
                final patient = state.extra as Map<String, dynamic>?;
                if (patient == null) return const PatientsScreen();
                return PatientDetailsScreen(patient: patient);
              }),
          GoRoute(
              path: '/appointments',
              name: 'appointments',
              builder: (_, __) => const AppointmentsScreen()),
          GoRoute(
              path: '/ai', name: 'ai', builder: (_, __) => const AiHubScreen()),
          GoRoute(
              path: '/ai/xray-analysis',
              name: 'xray-analysis',
              builder: (_, __) => const XRayAnalysisScreen()),
          GoRoute(
              path: '/ai/treatment-planner',
              name: 'treatment-planner',
              builder: (_, __) => const TreatmentPlannerScreen()),
          GoRoute(
              path: '/ai/chatbot',
              name: 'chatbot',
              builder: (_, __) => const DentalChatbotScreen()),
          GoRoute(
              path: '/admin-control',
              name: 'admin-control',
              builder: (_, __) => const AdminControlScreen()),
          GoRoute(
              path: '/appointments-log',
              name: 'appointments-log',
              builder: (_, __) => const AppointmentsHistoryScreen()),
          GoRoute(
              path: '/billing',
              name: 'billing',
              builder: (_, __) => const UnifiedBillingScreen()),
        ],
      ),
    ],
  );
});

class _GoRouterRefreshStream extends ChangeNotifier {
  _GoRouterRefreshStream(Stream<AuthState> stream) {
    _subscription = stream.asBroadcastStream().listen(
      (authState) {
        debugPrint('🔄 GoRouter Refresh triggered: ${authState.event}');
        notifyListeners();
      },
    );
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
