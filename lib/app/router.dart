import '../features/trader/trader_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/constants/app_constants.dart';
import '../features/onboarding/screens/splash_screen.dart';
import '../features/onboarding/screens/language_selection_screen.dart';
import '../features/onboarding/screens/landing_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/auth/screens/link_google_screen.dart';
import '../features/auth/screens/change_mobile_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/otp_verification_screen.dart';
import '../features/auth/screens/new_password_screen.dart';
import '../features/auth/screens/collector_invitation_screen.dart';
import '../features/auth/screens/trader_application_screen.dart';
import '../features/auth/screens/trader_application_status_screen.dart';
import '../features/collector/collector_dashboard.dart';
import '../features/admin/admin_dashboard.dart';
import '../features/admin/admin_api.dart';
import '../features/household/screens/household_dashboard_screen.dart';
import '../features/household/screens/household_section.dart';
import '../features/household/services/household_api_service.dart';
import '../features/auth/services/auth_service.dart';
import '../features/auth/services/google_identity_provider.dart';
import '../features/auth/services/session_controller.dart';

/// Route guards depend on server-verified session state, not a role choice.
final GoRouter appRouter = createAppRouter();

GoRouter createAppRouter({
  String? initialLocation,
  SessionController? sessionController,
  AuthService? authService,
  GoogleIdentityProvider? googleIdentityProvider,
  HouseholdApiService? householdApiService,
  AdminApi? adminApi,
}) {
  final session = sessionController ?? SessionController.instance;
  return GoRouter(
    initialLocation: initialLocation ?? AppConstants.routeSplash,
    debugLogDiagnostics: false,
    refreshListenable: session,
    redirect: (context, state) {
      final path = state.uri.path;
      final householdSection = HouseholdSection.atPath(path);
      final isDashboard = path.startsWith('/dashboard/');
      final isMobileChangeOtp =
          state.pathParameters['purpose'] == 'phone-change';
      final protected = isDashboard ||
          path == AppConstants.routeChangeMobile ||
          path == AppConstants.routeLinkGoogle ||
          isMobileChangeOtp;

      if (protected) {
        if (session.status == SessionStatus.unknown ||
            session.status == SessionStatus.unavailable) {
          return householdSection == null ||
                  householdSection == HouseholdSection.home
              ? AppConstants.routeSplash
              : Uri(
                  path: AppConstants.routeSplash,
                  queryParameters: {'household': householdSection.path},
                ).toString();
        }
        if (!session.isAuthenticated) return AppConstants.routeLogin;
        if (isDashboard &&
            path != session.dashboardPath &&
            !(householdSection != null &&
                session.dashboardPath ==
                    AppConstants.routeHouseholdDashboard)) {
          return session.dashboardPath;
        }
      }

      if (session.isAuthenticated &&
          (path == AppConstants.routeSplash ||
              path == AppConstants.routeLanding ||
              path == AppConstants.routeLogin ||
              path == AppConstants.routeRegister)) {
        if (path == AppConstants.routeSplash &&
            session.dashboardPath == AppConstants.routeHouseholdDashboard) {
          final destination = state.uri.queryParameters['household'];
          final section =
              destination == null ? null : HouseholdSection.atPath(destination);
          if (section != null) return section.path;
        }
        return session.dashboardPath;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppConstants.routeSplash,
        name: 'splash',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: SplashScreen(
            sessionController: session,
            householdDestination: state.uri.queryParameters['household'],
          ),
        ),
      ),
      GoRoute(
        path: AppConstants.routeLanguage,
        name: 'language',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: const LanguageSelectionScreen(),
        ),
      ),
      GoRoute(
        path: AppConstants.routeLanding,
        name: 'landing',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: const LandingScreen(),
        ),
      ),
      GoRoute(
        path: AppConstants.routeLogin,
        name: 'login',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: LoginScreen(
            sessionController: session,
            googleIdentityProvider: googleIdentityProvider,
          ),
        ),
      ),
      GoRoute(
        path: AppConstants.routeRegister,
        name: 'register',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: RegisterScreen(
            authService: authService,
            googleIdentityProvider: googleIdentityProvider,
          ),
        ),
      ),
      GoRoute(
        path: AppConstants.routeLinkGoogle,
        name: 'link-google',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: LinkGoogleScreen(
            sessionController: session,
            googleIdentityProvider: googleIdentityProvider,
          ),
        ),
      ),
      GoRoute(
        path: AppConstants.routeChangeMobile,
        name: 'change-mobile',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: ChangeMobileScreen(
            authService: authService,
            sessionController: session,
            googleIdentityProvider: googleIdentityProvider,
          ),
        ),
      ),
      GoRoute(
        path: AppConstants.routeForgotPassword,
        name: 'forgot-password',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: ForgotPasswordScreen(authService: authService),
        ),
      ),
      GoRoute(
        path: AppConstants.routeOtpVerification,
        name: 'otp-verification',
        redirect: (context, state) {
          final purpose = OtpPurposeLabel.fromRoute(
            state.pathParameters['purpose'],
          );
          return purpose == null ? AppConstants.routeLogin : null;
        },
        pageBuilder: (context, state) {
          final purpose = OtpPurposeLabel.fromRoute(
            state.pathParameters['purpose'],
          );
          if (purpose == null) {
            return _buildPage(
              state: state,
              child: const SizedBox.shrink(),
            );
          }
          return _buildPage(
            state: state,
            child: OtpVerificationScreen(
              purpose: purpose,
              phoneNumber: state.extra is String ? state.extra as String : null,
              authService: authService,
              sessionController: session,
            ),
          );
        },
      ),
      GoRoute(
        path: AppConstants.routeNewPassword,
        name: 'new-password',
        pageBuilder: (context, state) {
          final extra = state.extra;
          final resetData = extra is Map ? extra : const <String, String>{};
          return _buildPage(
            state: state,
            child: NewPasswordScreen(
              mobile: resetData['mobile'] as String?,
              resetToken: resetData['reset_token'] as String?,
              authService: authService,
              sessionController: session,
            ),
          );
        },
      ),
      GoRoute(
        path: AppConstants.routeCollectorInvitation,
        name: 'collector-invitation',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: const CollectorInvitationScreen(),
        ),
      ),
      GoRoute(
        path: AppConstants.routeTraderInvitation,
        name: 'trader-invitation',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: const CollectorInvitationScreen(trader: true),
        ),
      ),
      GoRoute(
        path: AppConstants.routeTraderApplication,
        name: 'trader-application',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: const TraderApplicationScreen(),
        ),
      ),
      GoRoute(
        path: AppConstants.routeTraderApplicationStatus,
        name: 'trader-application-status',
        pageBuilder: (context, state) => _buildPage(
          state: state,
          child: const TraderApplicationStatusScreen(),
        ),
      ),
      for (final section in HouseholdSection.values)
        GoRoute(
          path: section.path,
          name: section == HouseholdSection.home
              ? 'household-dashboard'
              : 'household-${section.segment}',
          pageBuilder: (context, state) => NoTransitionPage<void>(
            key: const ValueKey('household-dashboard'),
            child: HouseholdDashboardScreen(
              sessionController: session,
              apiService: householdApiService,
              section: section,
            ),
          ),
        ),
      GoRoute(
        path: AppConstants.routeCollectorDashboard,
        name: 'collector-dashboard',
        builder: (context, state) => CollectorDashboard(session: session),
      ),
      GoRoute(
        path: AppConstants.routeTraderDashboard,
        name: 'trader-dashboard',
        builder: (context, state) => TraderDashboard(session: session),
      ),
      GoRoute(
        path: AppConstants.routeAdminDashboard,
        name: 'admin-dashboard',
        builder: (context, state) =>
            AdminDashboard(session: session, api: adminApi),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('Page not found: ${state.uri}'),
      ),
    ),
  );
}

CustomTransitionPage<void> _buildPage({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurveTween(curve: Curves.easeInOut).animate(animation),
        child: child,
      );
    },
  );
}
