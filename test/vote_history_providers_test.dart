import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;

import 'package:jawny_samorzad/data/models/models.dart';
import 'package:jawny_samorzad/features/councillor_profile/councillor_profile_providers.dart';

void main() {
  // rootBundle potrzebuje zainicjalizowanego "silnika" Fluttera.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => rootBundle.clear());

  test('zmiana zakresu dat sama przelicza historię głosowań', () async {
    // ProviderContainer = ProviderScope bez widgetów. Idealny do testów logiki.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const mandateId = 'mandate-001';

    // listen zamiast read: providery są autoDispose, a bez słuchacza
    // zostałyby zwolnione między kolejnymi krokami testu.
    container.listen(voteHistoryProvider(mandateId), (_, _) {});

    // Domyślnie: cały mandat → 3 głosowania.
    expect(await container.read(voteHistoryProvider(mandateId).future), hasLength(3));

    // Wybór zakresu: tylko jesień 2025 → zostaje sesja XVIII.
    container.read(voteDateRangeProvider(mandateId).notifier).setRange(
          DateTimeRange(start: DateTime(2025, 9, 1), end: DateTime(2025, 12, 31)),
        );
    final autumn = await container.read(voteHistoryProvider(mandateId).future);
    expect(autumn.map((r) => r.voting.id), ['vot-003']);

    // Reset → znowu cały mandat.
    container.read(voteDateRangeProvider(mandateId).notifier).reset();
    expect(await container.read(voteHistoryProvider(mandateId).future), hasLength(3));
  });

  test('filtry zawężają listę, ale nie zmieniają statystyk', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const id = 'mandate-001';
    container.listen(filteredVoteHistoryProvider(id), (_, _) {});
    container.listen(councillorStatsProvider(id), (_, _) {});
    final filter = container.read(voteHistoryFilterProvider(id).notifier);

    Future<List<String>> ids() async {
      await container.read(voteHistoryProvider(id).future);
      return container.read(filteredVoteHistoryProvider(id)).requireValue.map((r) => r.voting.id).toList();
    }

    expect(await ids(), hasLength(3));

    // Bez polskich znaków i bez wielkich liter: „BUDZET” znajduje „budżetu”.
    filter.setQuery('BUDZET');
    expect(await ids(), ['vot-001']);

    // Każde słowo musi wystąpić (AND), w dowolnej kolejności.
    filter.setQuery('parkowania opłat');
    expect(await ids(), ['vot-002']);

    // Chip decyzji: Jan był przeciw tylko w vot-002.
    filter.setQuery('');
    filter.toggleDecision(VoteDecision.against);
    expect(await ids(), ['vot-002']);
    filter.toggleDecision(VoteDecision.against); // drugie kliknięcie odznacza
    expect(await ids(), hasLength(3));

    // Statystyki liczą z całego zakresu dat – filtry tekstowe ich nie dotyczą.
    filter.setQuery('budzet');
    final stats = await container.read(councillorStatsProvider(id).future);
    expect(stats.total, 3);

    filter.clear();
    expect(container.read(voteHistoryFilterProvider(id)).isActive, isFalse);
  });

  test('isResolutionVote rozpoznaje głosowania nad uchwałami po tytule z BIP', () {
    VoteRecord record(String subject) => VoteRecord(
          voting: Voting(
            id: 'v',
            sessionId: 's',
            subject: subject,
            votedAt: DateTime(2025),
            votesFor: 0,
            votesAgainst: 0,
            votesAbstain: 0,
            votesAbsent: 0,
            result: VotingResult.unknown,
          ),
          decision: VoteDecision.forVote,
        );

    expect(record('5. Podjęcie uchwały w sprawie budżetu.').isResolutionVote, isTrue);
    expect(record('Głosowanie nad podjęciem uchwały zmieniającej …').isResolutionVote, isTrue);
    // Głosowanie nad PORZĄDKIEM obrad, nie nad samą uchwałą.
    expect(record('1. Wprowadzenie do porządku obrad projektu uchwały …').isResolutionVote, isFalse);
    expect(record('7. Wniosek o zamknięcie dyskusji.').isResolutionVote, isFalse);
  });
}
