import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/councillor_profile/councillor_profile_screen.dart';
import '../features/councillors_list/councillors_list_screen.dart';
import '../features/topics/topics_screen.dart';
import '../features/voting_details/voting_details_screen.dart';

/// Wszystkie ekrany aplikacji w jednym miejscu.
/// Adresy działają jak w przeglądarce: /radny/mandate-001 otwiera profil.
///
/// Router w providerze, a nie w globalnej zmiennej: GoRouter pamięta bieżący
/// ekran. Globalny obiekt przeżyłby ProviderScope, więc każdy test startowałby
/// tam, gdzie skończył poprzedni. Provider = nowy router dla każdego scope'a.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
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
      GoRoute(
        path: TopicsScreen.routePath,
        builder: (context, state) => TopicsScreen(pickMode: state.uri.queryParameters['wybor'] == '1'),
      ),
      GoRoute(
        path: VotingDetailsScreen.routePath,
        builder: (context, state) =>
            VotingDetailsScreen(votingId: state.pathParameters['votingId']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
