import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/open_url.dart';
import '../../core/widgets/councillor_avatar.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/vote_badges.dart';
import '../../core/widgets/vote_decision_style.dart';
import '../../data/models/models.dart';
import '../councillor_profile/councillor_profile_screen.dart';
import 'voting_details_providers.dart';

/// Jedno głosowanie: wynik, sumy i imienna lista – kto jak głosował.
class VotingDetailsScreen extends ConsumerWidget {
  const VotingDetailsScreen({super.key, required this.votingId});

  final String votingId;

  static const routePath = '/glosowanie/:votingId';
  static String location(String votingId) => '/glosowanie/$votingId';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(votingDetailsProvider(votingId));
    return Scaffold(
      appBar: AppBar(title: const Text('Głosowanie')),
      body: switch (details) {
        AsyncValue(:final value?) => _Body(details: value),
        AsyncValue(:final error?) => ErrorView(
          message: 'Nie udało się wczytać głosowania.\n$error',
          onRetry: () => ref.invalidate(votingDetailsProvider(votingId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.details});

  final VotingDetails details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final voting = details.voting;
    final session = details.session;
    final sourceUrl = details.sourceUrl;
    final sessionUrl = session.sourceUrl;

    final local = voting.votedAt.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    final meta = [
      if (session.number != null) 'Sesja ${session.number}',
      '${formatDate(local)}, $time',
      if (details.resolution?.number != null)
        'Uchwała nr ${details.resolution!.number}',
    ].join(' · ');

    // Uczciwość wobec użytkownika: jeśli źródło ma mniej imiennych głosów
    // niż wynika z sum, mówimy o tym, zamiast udawać pełną listę.
    final incomplete = details.namedCount < details.expectedCount;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(details.title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(meta, style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ResultBadge(result: voting.result),
                  Text(
                    'Za ${voting.votesFor} · Przeciw ${voting.votesAgainst} · '
                    'Wstrzymało się ${voting.votesAbstain} · '
                    'Nieobecni ${voting.votesAbsent}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  if (sourceUrl != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => openExternalUrl(context, sourceUrl),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Wyniki (PDF)'),
                    ),
                  if (sessionUrl != null)
                    TextButton.icon(
                      onPressed: () => openExternalUrl(context, sessionUrl),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Strona sesji'),
                    ),
                ],
              ),
              if (incomplete)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Imienne głosy w źródle: ${details.namedCount} '
                    'z ${details.expectedCount} radnych.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (final decision in VoteDecisionStyle.ordered)
          if (details.byDecision[decision] case final group?
              when group.isNotEmpty)
            _DecisionGroup(decision: decision, councillors: group),
        if (details.byDecision[VoteDecision.unknown] case final group?
            when group.isNotEmpty)
          _DecisionGroup(decision: VoteDecision.unknown, councillors: group),
      ],
    );
  }
}

/// Nagłówek grupy („Przeciw · 4”) i radni, którzy tak zagłosowali.
class _DecisionGroup extends StatelessWidget {
  const _DecisionGroup({required this.decision, required this.councillors});

  final VoteDecision decision;
  final List<CouncillorSummary> councillors;

  /// Liczba mnoga do nagłówka – `decision.label` jest w liczbie pojedynczej
  /// („Wstrzymał(a) się”), a tu opisujemy grupę osób.
  static String _groupLabel(VoteDecision d) => switch (d) {
    VoteDecision.forVote => 'Za',
    VoteDecision.against => 'Przeciw',
    VoteDecision.abstain => 'Wstrzymali się',
    VoteDecision.absent => 'Nieobecni',
    VoteDecision.unknown => 'Brak danych',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = VoteDecisionStyle.of(decision);
    final label = _groupLabel(decision);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 24),
        // Semantics(header): czytnik ekranu pozwala skakać między nagłówkami.
        Semantics(
          header: true,
          label: '$label: ${councillors.length}',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Icon(
                  style.icon,
                  size: 20,
                  color: style.color(theme.brightness),
                ),
                const SizedBox(width: 8),
                Text(label, style: theme.textTheme.titleMedium),
                const SizedBox(width: 8),
                // Liczba w kolorze tekstu – kolor niesie ikona (zasada z palety).
                Text(
                  '${councillors.length}',
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
        for (final c in councillors)
          ListTile(
            dense: true,
            leading: CouncillorAvatar(
              person: c.person,
              color: colorFromHex(c.party?.colorHex),
              radius: 16,
            ),
            title: Text(c.person.fullName),
            subtitle: c.party == null
                ? null
                : Text(c.party!.shortName ?? c.party!.name),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.push(CouncillorProfileScreen.location(c.mandate.id)),
          ),
      ],
    );
  }
}
