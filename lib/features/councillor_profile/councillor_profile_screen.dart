import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/error_view.dart';
import 'councillor_profile_providers.dart';
import 'widgets/date_range_filter.dart';
import 'widgets/details_panel.dart';
import 'widgets/profile_header.dart';
import 'widgets/stats_section.dart';
import 'widgets/vote_history_filter_bar.dart';
import 'widgets/vote_history_section.dart';

/// Profil radnego: stały nagłówek + trzy zakładki
/// (Głosowania · Statystyki · Szczegóły).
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
        // DefaultTabController łączy TabBar z TabBarView bez ręcznego
        // TabControllera (i bez StatefulWidget z vsync). Wystarczy, bo nie
        // przełączamy zakładek z kodu.
        data: (d) => DefaultTabController(
          length: 3,
          child: Column(
            children: [
              // Nagłówek POZA zakładkami – zawsze widać, czyj to profil.
              ProfileHeader(summary: d.summary),
              const TabBar(
                tabs: [
                  Tab(text: 'Głosowania'),
                  Tab(text: 'Statystyki'),
                  Tab(text: 'Szczegóły'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _KeepAlive(
                      child: CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(
                            child: DateRangeFilter(
                              mandateId: mandateId,
                              mandateStart: d.summary.mandate.startDate,
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: VoteHistoryFilterBar(mandateId: mandateId),
                          ),
                          VoteHistorySection(mandateId: mandateId),
                          const SliverToBoxAdapter(child: SizedBox(height: 24)),
                        ],
                      ),
                    ),
                    _KeepAlive(
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          // Ten sam filtr co w „Głosowaniach” – stan jest w
                          // providerze, więc oba przyciski pokazują ten sam zakres.
                          DateRangeFilter(
                            mandateId: mandateId,
                            mandateStart: d.summary.mandate.startDate,
                          ),
                          StatsSection(mandateId: mandateId),
                        ],
                      ),
                    ),
                    _KeepAlive(child: DetailsPanel(details: d)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Utrzymuje zakładkę „przy życiu”, gdy nie jest widoczna.
///
/// Domyślnie TabBarView USUWA niewidoczne zakładki z drzewa widgetów. Skutki:
///  • po powrocie lista zaczyna się od góry (przepada pozycja przewinięcia),
///  • providery `autoDispose` tracą słuchaczy i się zwalniają – przy wyjściu
///    do „Szczegółów” zginąłby nawet wybrany zakres dat (nikt go nie obserwuje).
/// AutomaticKeepAliveClientMixin mówi przewijanemu rodzicowi: „nie wyrzucaj mnie”.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context); // wymagane przez mixin
    return widget.child;
  }
}
