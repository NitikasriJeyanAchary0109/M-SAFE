import 'package:go_router/go_router.dart';
import 'data/repositories/auth_repository.dart';
import 'domain/models.dart';
import 'ui/features/auth/auth_pages.dart';
import 'ui/features/provisioning/create_account_page.dart';
import 'ui/features/staff/staff_pages.dart';
import 'ui/features/worker/worker_pages.dart';

GoRouter buildAppRouter(AuthRepository auth) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: auth,
    redirect: (context, state) {
      if (!auth.isInitialized) return null;
      final loc = state.matchedLocation;
      final user = auth.user;

      if (loc == '/' || loc == '/roles' || loc.startsWith('/login/')) {
        return null;
      }
      if (user == null) return '/roles';

      if (loc.startsWith('/worker') && user.role != MsafeRole.mineWorker) {
        return user.role.homeRoute;
      }
      if (loc.startsWith('/shift-in-charge') && user.role != MsafeRole.shiftIncharge) {
        return user.role.homeRoute;
      }
      if (loc.startsWith('/safety-officer') && user.role != MsafeRole.safetyOfficer) {
        return user.role.homeRoute;
      }
      if (loc == '/manager' && user.role != MsafeRole.mineManager) {
        return user.role.homeRoute;
      }
      if ((loc == '/create/worker' || loc == '/create/shift-in-charge') && !user.role.isOfficerOrManager) {
        return user.role.homeRoute;
      }
      if (loc == '/create/safety-officer' && user.role != MsafeRole.mineManager) {
        return user.role.homeRoute;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SplashPage()),
      GoRoute(path: '/roles', builder: (_, _) => const RoleSelectPage()),
      GoRoute(path: '/login/:slug', builder: (_, state) => LoginPage(slug: state.pathParameters['slug'] ?? 'worker')),
      GoRoute(path: '/worker', builder: (_, _) => const WorkerDashboardPage()),
      GoRoute(path: '/worker/profile', builder: (_, _) => const WorkerProfilePage()),
      GoRoute(path: '/shift-in-charge', builder: (_, _) => const StaffHomePage()),
      GoRoute(path: '/shift-in-charge/profile', builder: (_, _) => const StaffProfilePage()),
      GoRoute(path: '/safety-officer', builder: (_, _) => const StaffHomePage()),
      GoRoute(path: '/safety-officer/profile', builder: (_, _) => const StaffProfilePage()),
      GoRoute(path: '/manager', builder: (_, _) => const ManagerPage()),
      GoRoute(path: '/create/worker', builder: (_, _) => const CreateAccountPage(kind: 'worker')),
      GoRoute(path: '/create/shift-in-charge', builder: (_, _) => const CreateAccountPage(kind: 'shift_incharge')),
      GoRoute(path: '/create/safety-officer', builder: (_, _) => const CreateAccountPage(kind: 'safety_officer')),
    ],
  );
}
