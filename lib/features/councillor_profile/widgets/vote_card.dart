import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/open_url.dart';
import '../../../data/models/models.dart';

/// Jedno głosowanie w historii radnego.
class VoteCard extends StatelessWidget {
  const VoteCard({super.key, required this.record});

  final VoteRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final voting = record.voting;
    final resolution = record.resolution;
    final summary = resolution?.summary;
    final sourceUrl = record.sourceUrl;

    // voted_at ma w JSON-ie strefę (+01:00), więc DateTime.parse daje czas UTC.
    // toLocal() – inaczej głosowanie o 00:30 pokazałoby się z datą dnia wcześniej.
    final date = formatDate(voting.votedAt.toLocal());
    final meta = [
      date,
      if (resolution?.number != null) 'Uchwała nr ${resolution!.number}',
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(record.title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(meta, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            // Wrap zamiast Row – na wąskim ekranie druga plakietka przejdzie
            // do nowej linii zamiast powodować overflow.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _DecisionBadge(decision: record.decision),
                _ResultBadge(result: voting.result),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Za ${voting.votesFor} · Przeciw ${voting.votesAgainst} · '
              'Wstrzymało się ${voting.votesAbstain} (${voting.votesCast} głosujących)',
              style: theme.textTheme.bodyMedium,
            ),
            // „Pokaż streszczenie” i „Źródło” w jednym wierszu – karta jest niższa.
            _ExpandableSummary(
              summary: summary,
              trailing: sourceUrl == null
                  ? null
                  : TextButton.icon(
                      onPressed: () => openExternalUrl(context, sourceUrl),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Źródło'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Streszczenie rozwijane kliknięciem.
///
/// StatefulWidget, a NIE provider: „czy ta jedna karta jest rozwinięta”
/// to stan efemeryczny – nikt poza kartą go nie potrzebuje i może zniknąć
/// po przewinięciu listy. Providery trzymamy dla stanu, od którego zależą dane.
class _ExpandableSummary extends StatefulWidget {
  const _ExpandableSummary({required this.summary, this.trailing});

  /// null = uchwała bez streszczenia; wtedy widać tylko [trailing].
  final String? summary;

  /// Widget po prawej stronie wiersza z przyciskiem (tu: link „Źródło”).
  final Widget? trailing;

  @override
  State<_ExpandableSummary> createState() => _ExpandableSummaryState();
}

class _ExpandableSummaryState extends State<_ExpandableSummary> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Wrap, nie Row: przy wąskim ekranie lub dużej czcionce (ustawienia
        // dostępności) „Źródło” przejdzie do nowej linii zamiast overflow.
        // spaceBetween – gdy się mieszczą: jeden przycisk z lewej, drugi z prawej.
        Wrap(
          alignment: summary == null ? WrapAlignment.end : WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (summary != null)
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                label: Text(_expanded ? 'Ukryj streszczenie' : 'Pokaż streszczenie'),
              ),
            ?widget.trailing,
          ],
        ),
        // AnimatedSize płynnie zmienia wysokość zamiast „skakać”.
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: _expanded && summary != null
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(summary),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Kolor + ikona dla decyzji. Trzymamy to w warstwie UI (nie w enumie
/// w models.dart), bo model nie powinien zależeć od Fluttera.
({Color color, IconData icon}) _decisionStyle(VoteDecision d, Brightness b) {
  final dark = b == Brightness.dark;
  // W ciemnym motywie jaśniejsze odcienie – inaczej tekst ginie w tle.
  Color pick(MaterialColor c) => dark ? c.shade300 : c.shade800;
  return switch (d) {
    VoteDecision.forVote => (color: pick(Colors.green), icon: Icons.thumb_up_alt_outlined),
    VoteDecision.against => (color: pick(Colors.red), icon: Icons.thumb_down_alt_outlined),
    VoteDecision.abstain => (color: pick(Colors.amber), icon: Icons.remove_circle_outline),
    VoteDecision.absent => (color: pick(Colors.grey), icon: Icons.person_off_outlined),
    VoteDecision.unknown => (color: pick(Colors.grey), icon: Icons.help_outline),
  };
}

class _DecisionBadge extends StatelessWidget {
  const _DecisionBadge({required this.decision});

  final VoteDecision decision;

  @override
  Widget build(BuildContext context) {
    final style = _decisionStyle(decision, Theme.of(context).brightness);
    return _Badge(color: style.color, icon: style.icon, label: decision.label, strong: true);
  }
}

class _ResultBadge extends StatelessWidget {
  const _ResultBadge({required this.result});

  final VotingResult result;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (color, icon) = switch (result) {
      VotingResult.adopted => (scheme.primary, Icons.check_circle_outline),
      VotingResult.rejected => (scheme.error, Icons.cancel_outlined),
      VotingResult.unknown => (scheme.outline, Icons.help_outline),
    };
    return _Badge(color: color, icon: icon, label: result.label);
  }
}

/// Plakietka: kolor + ikona + tekst. Ikona jest ważna – sam kolor nie
/// wystarczy osobom z daltonizmem (czerwony/zielony).
class _Badge extends StatelessWidget {
  const _Badge({required this.color, required this.icon, required this.label, this.strong = false});

  final Color color;
  final IconData icon;
  final String label;

  /// Decyzja radnego – wyraźniejsze tło niż status uchwały.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: strong ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: strong ? null : Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
