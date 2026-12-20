import 'package:go_router/go_router.dart';

import '../features/councillor_profile/councillor_profile_screen.dart';
import '../features/councillors_list/councillors_list_screen.dart';

/// Wszystkie ekrany aplikacji w jednym miejscu.
/// Adresy działają jak w przeglądarce: /radny/mandate-001 otwiera profil.
final appRouter = GoRouter(
  routes: [
    GoRoute(
      path: CouncillorsListScreen.routePath,
      builder: (context, state) => const CouncillorsListScreen(),
    ),
    GoRoute(
      path: CouncillorProfileScreen.routePath,
      builder: (context, state) => CouncillorProfileScreen(
        mandateId: state.pathParameters['mandateId']!,
      ),
    ),
  ],
);
