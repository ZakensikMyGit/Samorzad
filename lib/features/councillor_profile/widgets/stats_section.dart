import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/error_view.dart';
import '../../../data/models/models.dart';
import '../councillor_profile_providers.dart';
import '../../../core/widgets/vote_decision_style.dart';

/// „Statystyki”: rozkład decyzji (segmentowany pasek) + trzy wskaźniki
/// procentowe (lista mierników). Liczone w zakresie z [DateRangeFilter].
class StatsSection extends ConsumerWidget {
  const StatsSection({super.key, required this.mandateId});

  final String mandateId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(councillorStatsProvider(mandateId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tytułu „Statystyki” już nie ma – mówi go zakładka.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => _showDefinitions(context),
                icon: const Icon(Icons.help_outline, size: 18),
                label: const Text('Jak liczymy?'),
              ),
            ],
          ),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          // Domyślnie Card scala całą zawartość w JEDEN węzeł dla czytnika
          // ekranu. Tu chcemy osobnych: TalkBack/VoiceOver ma przechodzić
          // po kolei po rozkładzie i każdym wskaźniku.
          semanticContainer: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            // Przy zmianie zakresu stare liczby zostają, aż przyjdą nowe.
            child: switch (stats) {
              AsyncValue(:final value?) => value.total == 0
                  ? const Text('Brak głosowań w wybranym okresie.')
                  : _StatsBody(stats: value),
              AsyncValue(:final error?) => ErrorView(
                  message: 'Nie udało się policzyć statystyk.\n$error',
                  onRetry: () => ref.invalidate(councillorStatsProvider(mandateId)),
                ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ),
      ],
    );
  }

  void _showDefinitions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => const SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Definition(
                'Obecność',
                'Głosowania, w których radny oddał głos (za, przeciw lub wstrzymał się), '
                    'spośród wszystkich głosowań w wybranym okresie.',
              ),
              _Definition(
                'Zgodność z klubem',
                'Jak często radny głosował tak samo jak większość pozostałych obecnych '
                    'członków swojego klubu. Pomijamy głosowania, w których radnego nie było, '
                    'z klubu nikt inny nie głosował albo był remis.',
              ),
              _Definition(
                'Zgodność z wynikiem',
                'Jak często głos radnego był zgodny z rozstrzygnięciem: „za” przy uchwale '
                    'przyjętej albo „przeciw” przy odrzuconej. Głosy „wstrzymał się” pomijamy, '
                    'bo nie są ani poparciem, ani sprzeciwem.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.stats});

  final CouncillorStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Rozkład głosów', style: theme.textTheme.titleSmall),
        Text(
          votingsCount(stats.total),
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        _DecisionBar(stats: stats),
        const SizedBox(height: 12),
        _DecisionLegend(stats: stats),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 8),
        _MeterRow(label: 'Obecność', ratio: stats.attendance),
        _MeterRow(label: 'Zgodność z klubem', ratio: stats.clubAlignment),
        _MeterRow(label: 'Zgodność z wynikiem', ratio: stats.outcomeAlignment),
      ],
    );
  }
}

/// Wysoki segmentowany pasek: jedna całość (wszystkie głosowania) podzielona
/// na części. Wybrany zamiast wykresu kołowego – długości na jednej linii
/// porównuje się dokładniej niż kąty.
class _DecisionBar extends StatelessWidget {
  const _DecisionBar({required this.stats});

  final CouncillorStats stats;

  static const _height = 28.0;
  static const _gap = 2.0; // odstęp w kolorze tła zamiast obramowań
  static const _minLabelWidth = 44.0; // węższy blok nie dostaje napisu

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final parts = [
      for (final d in VoteDecisionStyle.ordered)
        if ((stats.decisions[d] ?? 0) > 0) (d, stats.decisions[d]!),
    ];

    // Czytnik ekranu dostaje cały rozkład jednym zdaniem.
    final semantics = parts
        .map((p) => '${p.$1.label} ${p.$2} (${_pct(p.$2 / stats.total)})')
        .join(', ');

    return Semantics(
      label: 'Rozkład głosów: $semantics',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = constraints.maxWidth - _gap * (parts.length - 1);
          return Row(
            children: [
              for (final (i, (decision, count)) in parts.indexed) ...[
                if (i > 0) const SizedBox(width: _gap),
                _Segment(
                  width: available * count / stats.total,
                  style: VoteDecisionStyle.of(decision),
                  brightness: brightness,
                  label: _pct(count / stats.total),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.width,
    required this.style,
    required this.brightness,
    required this.label,
  });

  final double width;
  final VoteDecisionStyle style;
  final Brightness brightness;
  final String label;

  @override
  Widget build(BuildContext context) {
    // Etykietę pokazujemy tylko, jeśli się mieści – nigdy jej nie przycinamy.
    final showLabel = width >= _DecisionBar._minLabelWidth;
    return Container(
      width: width,
      height: _DecisionBar._height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: style.color(brightness),
        borderRadius: BorderRadius.circular(4),
      ),
      child: showLabel
          ? Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: style.onColor(brightness),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            )
          : null,
    );
  }
}

/// Legenda w kolejności bloków: próbka koloru + ikona + nazwa + liczba.
/// Pełni też rolę „widoku tabeli” – każda liczba jest tu czytelna,
/// nawet gdy blok był za wąski na napis.
class _DecisionLegend extends StatelessWidget {
  const _DecisionLegend({required this.stats});

  final CouncillorStats stats;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final textStyle = Theme.of(context).textTheme.bodyMedium;
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        for (final d in VoteDecisionStyle.ordered)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: VoteDecisionStyle.of(d).color(brightness),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Text('${d.label} ${stats.decisions[d] ?? 0}', style: textStyle),
            ],
          ),
      ],
    );
  }
}

/// Jeden wiersz listy mierników: nazwa i wynik w linii, cienki pasek pod spodem.
/// Neutralny niebieski bez „ostrzegawczych” kolorów – aplikacja pokazuje
/// fakty, nie ocenia, czy 60% zgodności z klubem to dobrze, czy źle.
class _MeterRow extends StatelessWidget {
  const _MeterRow({required this.label, required this.ratio});

  final String label;
  final Ratio ratio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final value = ratio.value;
    final secondary = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Semantics(
      label: value == null
          ? '$label: brak danych'
          : '$label: ${_pct(value)}, ${ratio.part} z ${_votingsLabel(ratio.whole)}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
                Text(
                  value == null ? '—' : _pct(value),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value ?? 0,
                minHeight: 8,
                // Tor = jaśniejszy (w ciemnym motywie: ciemniejszy) stopień tej samej barwy.
                color: dark ? const Color(0xFF338CED) : const Color(0xFF257DE0),
                backgroundColor: dark ? const Color(0xFF0E3D7E) : const Color(0xFFCCE3FD),
                // Bez animacji "wjeżdżania" i bez kropki na końcu toru (Material 3).
                stopIndicatorColor: Colors.transparent,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value == null
                  ? 'brak porównywalnych głosowań'
                  : '${ratio.part} z ${_votingsLabel(ratio.whole)}',
              style: secondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _Definition extends StatelessWidget {
  const _Definition(this.title, this.body);

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(body),
        ],
      ),
    );
  }
}

String _pct(double v) => '${(v * 100).round()}%';

/// Polska odmiana: 1 głosowania, 2–4 głosowań… – w dopełniaczu po „z”/„w”
/// wszystkie formy to „głosowań”, poza 1 („głosowania”).
String _votingsLabel(int n) => n == 1 ? '1 głosowania' : '$n głosowań';
