import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/error_view.dart';
import 'councillor_profile_providers.dart';
import 'widgets/details_panel.dart';
import 'widgets/profile_header.dart';
import 'widgets/vote_history_section.dart';

/// Profil radnego: stały nagłówek + przewijana część (szczegóły i głosowania).
class CouncillorProfileScreen extends ConsumerWidget {
  const CouncillorProfileScreen({super.key, required this.mandateId});

  static const routePath = '/radny/:mandateId';
  static String location(String mandateId) => '/radny/$mandateId';

  final String mandateId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(councillorDetailsProvider(mandateId));

    return Scaffold(
      appBar: AppBar(title: const Text('Profil radnego')),
      body: details.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          message: 'Nie udało się wczytać profilu.\n$error',
          onRetry: () => ref.invalidate(councillorDetailsProvider(mandateId)),
        ),
        data: (d) => Column(
          children: [
            // Nagłówek POZA listą przewijaną – zawsze widoczny,
            // niezależnie od tego, jak daleko przewinięto historię głosowań.
            ProfileHeader(summary: d.summary),
            const Divider(height: 1),
            // Expanded: lista dostaje całą pozostałą wysokość ekranu.
            // Bez niego CustomScrollView w Column nie wie, ile ma miejsca → błąd.
            Expanded(
              child: CustomScrollView(
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  SliverToBoxAdapter(child: DetailsPanel(details: d)),
                  VoteHistorySection(
                    mandateId: mandateId,
                    mandateStart: d.summary.mandate.startDate,
                  ),
                  // Odstęp od dolnej krawędzi / paska gestów.
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
