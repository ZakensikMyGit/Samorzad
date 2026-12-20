import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:jawny_samorzad/data/datasources/local_json_datasource.dart';
import 'package:jawny_samorzad/data/models/models.dart';
import 'package:jawny_samorzad/data/repositories/local_council_repository.dart';

/// Źródło danych z bazą zbudowaną w kodzie – do przypadków brzegowych,
/// których nie chcemy dopisywać do wspólnego JSON-a.
class _InMemoryDataSource extends LocalJsonDataSource {
  _InMemoryDataSource(this.db);

  final LocalDb db;

  @override
  Future<LocalDb> load() async => db;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => rootBundle.clear());

  final from = DateTime(2024, 1, 1);
  final to = DateTime(2030, 1, 1);

  group('statystyki na danych testowych (swinoujscie.json)', () {
    final repo = LocalCouncilRepository(LocalJsonDataSource());

    test('Jan Przykładowy: zawsze obecny, raz inaczej niż klub', () async {
      final s = await repo.getCouncillorStats('mandate-001', from: from, to: to);

      expect(s.total, 3);
      expect(s.decisions, {VoteDecision.forVote: 2, VoteDecision.against: 1});
      expect((s.attendance.part, s.attendance.whole), (3, 3));
      // vot-002: Jan przeciw, jedyny kolega z klubu (Piotr) za → niezgodny.
      expect((s.clubAlignment.part, s.clubAlignment.whole), (2, 3));
      // za+przyjęta, przeciw+odrzucona, za+przyjęta → 3 z 3.
      expect((s.outcomeAlignment.part, s.outcomeAlignment.whole), (3, 3));
    });

    test('Anna Testowa: nieobecność i „wstrzymała się” wypadają z mianowników', () async {
      final s = await repo.getCouncillorStats('mandate-002', from: from, to: to);

      expect((s.attendance.part, s.attendance.whole), (2, 3));
      // vot-002 – nieobecna (pomijamy); vot-001 zgodnie z Ewą; vot-003 nie.
      expect((s.clubAlignment.part, s.clubAlignment.whole), (1, 2));
      // vot-001 przeciw + przyjęta → niezgodna; vot-003 wstrzymała się → pominięte.
      expect((s.outcomeAlignment.part, s.outcomeAlignment.whole), (0, 1));
    });

    test('statystyki i historia liczą z tego samego zakresu dat', () async {
      // Tylko jesień 2025 → jedno głosowanie (sesja XVIII).
      final autumnFrom = DateTime(2025, 9, 1), autumnTo = DateTime(2025, 12, 31);
      final s = await repo.getCouncillorStats('mandate-001', from: autumnFrom, to: autumnTo);
      final h = await repo.getVoteHistory('mandate-001', from: autumnFrom, to: autumnTo);

      expect(s.total, h.length);
      expect(s.total, 1);
    });
  });

  test('remis w klubie = brak jednoznacznej większości, głosowania nie liczymy', () async {
    Mandate m(String id) => Mandate(
          id: id,
          personId: 'p-$id',
          termId: 't',
          partyId: 'club',
          startDate: DateTime(2024, 5, 7),
        );
    final db = LocalDb(
      jurisdictions: const [],
      bodies: const [],
      terms: const [],
      parties: const [],
      persons: const [],
      mandates: [m('a'), m('b'), m('c')],
      committees: const [],
      committeeMemberships: const [],
      assetDeclarations: const [],
      sessions: const [],
      resolutions: const [],
      votings: [
        Voting(
          id: 'v1',
          sessionId: 's',
          subject: 'Test',
          votedAt: DateTime(2025, 1, 1),
          votesFor: 1,
          votesAgainst: 1,
          votesAbstain: 1,
          votesAbsent: 0,
          result: VotingResult.rejected,
        ),
      ],
      votes: const [
        Vote(votingId: 'v1', mandateId: 'a', decision: VoteDecision.abstain),
        // Koledzy z klubu: 1 za, 1 przeciw → remis.
        Vote(votingId: 'v1', mandateId: 'b', decision: VoteDecision.forVote),
        Vote(votingId: 'v1', mandateId: 'c', decision: VoteDecision.against),
      ],
    );
    final repo = LocalCouncilRepository(_InMemoryDataSource(db));

    final s = await repo.getCouncillorStats('a', from: from, to: to);

    expect(s.clubAlignment.whole, 0);
    expect(s.clubAlignment.value, isNull); // UI pokaże „—” i „brak porównywalnych głosowań”
  });
}
