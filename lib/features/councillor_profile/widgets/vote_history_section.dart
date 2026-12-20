import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/error_view.dart';
import '../councillor_profile_providers.dart';
import 'vote_card.dart';

/// „Historia głosowań”: nagłówek z filtrem dat + lista kart.
///
/// Zwraca SLIVER (fragment CustomScrollView), a nie zwykły widget. Dzięki temu
/// karty budują się leniwie – tylko te widoczne na ekranie – nawet przy
/// kilkuset głosowaniach w kadencji. Alternatywa „ListView(shrinkWrap: true)
/// w środku innej przewijanej listy” zbudowałaby od razu wszystkie karty.
class VoteHistorySection extends ConsumerWidget {
  const VoteHistorySection({super.key, required this.mandateId, required this.mandateStart});

  final String mandateId;

  /// Najwcześniejsza data do wyboru w kalendarzu.
  final DateTime mandateStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(voteHistoryProvider(mandateId));
    final range = ref.watch(effectiveVoteDateRangeProvider(mandateId)).value;
    final isCustomRange = ref.watch(voteDateRangeProvider(mandateId)) != null;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: _FilterHeader(
            range: range,
            isCustomRange: isCustomRange,
            count: history.value?.length,
            onPick: range == null ? null : () => _pickRange(context, ref, range),
            onReset: () => ref.read(voteDateRangeProvider(mandateId).notifier).reset(),
          ),
        ),
        // Cienki pasek postępu przy przeładowaniu po zmianie zakresu –
        // stara lista zostaje widoczna, zamiast znikać na rzecz kółka.
        if (history.isLoading && history.hasValue)
          const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
        switch (history) {
          // Kolejność ma znaczenie: AsyncValue przy przeładowaniu ma JEDNOCZEŚNIE
          // stare dane i isLoading = true, więc najpierw sprawdzamy dane.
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

  Future<void> _pickRange(BuildContext context, WidgetRef ref, DateTimeRange current) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: mandateStart,
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: current,
      helpText: 'Zakres głosowań',
      saveText: 'Zastosuj',
    );
    // null = użytkownik anulował. Nie trzeba sprawdzać context.mounted,
    // bo po await używamy tylko ref, nie context.
    if (picked != null) {
      ref.read(voteDateRangeProvider(mandateId).notifier).setRange(picked);
    }
  }
}

class _FilterHeader extends StatelessWidget {
  const _FilterHeader({
    required this.range,
    required this.isCustomRange,
    required this.count,
    required this.onPick,
    required this.onReset,
  });

  final DateTimeRange? range;
  final bool isCustomRange;
  final int? count;
  final VoidCallback? onPick;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = range;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            count == null ? 'Historia głosowań' : 'Historia głosowań ($count)',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPick,
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    r == null ? 'Wczytywanie…' : '${formatDate(r.start)} – ${formatDate(r.end)}',
                  ),
                ),
              ),
              if (isCustomRange)
                IconButton(
                  tooltip: 'Przywróć cały mandat',
                  onPressed: onReset,
                  icon: const Icon(Icons.restart_alt),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
