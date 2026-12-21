import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/error_view.dart';
import '../councillor_profile_providers.dart';
import 'vote_card.dart';

/// Zakładka „Głosowania”: licznik + lista kart.
/// Zakres dat ustawia [DateRangeFilter] (wspólny ze statystykami),
/// wyszukiwarkę i chipy – [VoteHistoryFilterBar] (tylko dla listy).
///
/// Zwraca SLIVER (fragment CustomScrollView), a nie zwykły widget. Dzięki temu
/// karty budują się leniwie – tylko te widoczne na ekranie – nawet przy
/// kilkuset głosowaniach w kadencji. Alternatywa „ListView(shrinkWrap: true)
/// w środku innej przewijanej listy” zbudowałaby od razu wszystkie karty.
class VoteHistorySection extends ConsumerWidget {
  const VoteHistorySection({super.key, required this.mandateId});

  final String mandateId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(filteredVoteHistoryProvider(mandateId));
    final filter = ref.watch(voteHistoryFilterProvider(mandateId));
    final shown = history.value?.length;
    // Liczba PRZED filtrami – do napisu „12 z 459 głosowań”.
    final total = ref.watch(voteHistoryProvider(mandateId)).value?.length;
    final countLabel = switch ((shown, total)) {
      (final s?, final t?) when filter.isActive => '$s z ${votingsCountGenitive(t)}',
      (final s?, _) => votingsCount(s),
      _ => '',
    };

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            // Tytuł mówi zakładka „Głosowania” – tu tylko liczba w zakresie.
            child: Text(
              countLabel,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        // Cienki pasek postępu przy przeładowaniu po zmianie zakresu –
        // stara lista zostaje widoczna, zamiast znikać na rzecz kółka.
        if (history.isLoading && history.hasValue)
          const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
        switch (history) {
          // Kolejność ma znaczenie: AsyncValue przy przeładowaniu ma JEDNOCZEŚNIE
          // stare dane i isLoading = true, więc najpierw sprawdzamy dane.
          // Pusto przez filtry ≠ pusto w okresie: w pierwszym przypadku dajemy
          // jedno kliknięcie, żeby wrócić do pełnej listy.
          AsyncValue(:final value?) when value.isEmpty && filter.isActive => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    const Text('Brak głosowań pasujących do filtrów.'),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: ref.read(voteHistoryFilterProvider(mandateId).notifier).clear,
                      icon: const Icon(Icons.filter_alt_off),
                      label: const Text('Wyczyść filtry'),
                    ),
                  ],
                ),
              ),
            ),
          AsyncValue(:final value?) when value.isEmpty => const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Brak głosowań w wybranym okresie.')),
              ),
            ),
          AsyncValue(:final value?) => SliverList.builder(
              itemCount: value.length,
              itemBuilder: (context, i) => VoteCard(record: value[i]),
            ),
          AsyncValue(:final error?) => SliverToBoxAdapter(
              child: ErrorView(
                message: 'Nie udało się wczytać głosowań.\n$error',
                onRetry: () => ref.invalidate(voteHistoryProvider(mandateId)),
              ),
            ),
          _ => const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        },
      ],
    );
  }
}
