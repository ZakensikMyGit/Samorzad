import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import 'vote_decision_style.dart';

/// Decyzja radnego (Za / Przeciw / …) – na karcie w historii.
class DecisionBadge extends StatelessWidget {
  const DecisionBadge({super.key, required this.decision});

  final VoteDecision decision;

  @override
  Widget build(BuildContext context) {
    final style = VoteDecisionStyle.of(decision);
    return InfoBadge(
      color: style.color(Theme.of(context).brightness),
      icon: style.icon,
      label: decision.label,
      strong: true,
    );
  }
}

/// Wynik głosowania (Przyjęta / Odrzucona) – na karcie i na ekranie głosowania.
class ResultBadge extends StatelessWidget {
  const ResultBadge({super.key, required this.result});

  final VotingResult result;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (color, icon) = switch (result) {
      VotingResult.adopted => (scheme.primary, Icons.check_circle_outline),
      VotingResult.rejected => (scheme.error, Icons.cancel_outlined),
      VotingResult.unknown => (scheme.outline, Icons.help_outline),
    };
    return InfoBadge(color: color, icon: icon, label: result.label);
  }
}

/// Plakietka: kolor + ikona + tekst. Ikona i podpis są obowiązkowe – sam kolor
/// nie wystarczy osobom z daltonizmem.
///
/// Tekst ma ZWYKŁY kolor tekstu, nie kolor decyzji: żółty napis na jasnym tle
/// ma kontrast ~1.9:1 (nieczytelny). Kolor niosą ikona i tło plakietki.
class InfoBadge extends StatelessWidget {
  const InfoBadge({
    super.key,
    required this.color,
    required this.icon,
    required this.label,
    this.strong = false,
  });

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
        color: color.withValues(alpha: strong ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: strong ? null : Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
