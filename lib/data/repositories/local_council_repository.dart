import '../../core/utils/formatters.dart';
import '../datasources/local_json_datasource.dart';
import '../models/models.dart';
import 'council_repository.dart';

/// Implementacja na lokalnym JSON-ie. "JOIN-y" robimy w pamięci –
/// w wersji Supabase te same metody będą zwykłymi zapytaniami/widokami SQL.
class LocalCouncilRepository implements CouncilRepository {
  LocalCouncilRepository(this._ds);

  final LocalJsonDataSource _ds;

  @override
  Future<List<Jurisdiction>> getJurisdictions() async =>
      (await _ds.load()).jurisdictions.where((j) => j.isActive).toList();

  @override
  Future<List<CouncillorSummary>> getCouncillors(String jurisdictionId) async {
    final db = await _ds.load();
    final bodyIds = db.bodies
        .where((b) => b.jurisdictionId == jurisdictionId && b.type == BodyType.cityCouncil)
        .map((b) => b.id)
        .toSet();
    // bieżąca kadencja = najnowsza bez daty końca
    final currentTermIds =
        db.terms.where((t) => bodyIds.contains(t.bodyId) && t.endDate == null).map((t) => t.id).toSet();

    final result = db.mandates
        .where((m) => currentTermIds.contains(m.termId) && m.isActive)
        .map((m) => _summary(db, m))
        .toList()
      ..sort(_byName);
    return result;
  }

  @override
  Future<CouncillorDetails> getCouncillorDetails(String mandateId) async {
    final db = await _ds.load();
    final mandate = db.mandates.firstWhere((m) => m.id == mandateId);

    final committees = db.committeeMemberships
        .where((cm) => cm.mandateId == mandateId)
        .map((cm) => (db.committees.firstWhere((c) => c.id == cm.committeeId), cm.role))
        .toList();

    final declarations = db.assetDeclarations.where((d) => d.mandateId == mandateId).toList()
      ..sort((a, b) => b.year.compareTo(a.year));

    return CouncillorDetails(
      summary: _summary(db, mandate),
      committees: committees,
      declarations: declarations,
    );
  }

  @override
  Future<List<VoteRecord>> getVoteHistory(
    String mandateId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final db = await _ds.load();
    final resolutionsById = {for (final r in db.resolutions) r.id: r};

    final records = [
      for (final (vote, voting) in _votesInRange(db, mandateId, from, to))
        VoteRecord(
          voting: voting,
          resolution: resolutionsById[voting.resolutionId],
          decision: vote.decision,
        ),
    ]..sort((a, b) => b.voting.votedAt.compareTo(a.voting.votedAt));
    return records;
  }

  @override
  Future<VotingDetails> getVotingDetails(String votingId) async {
    final db = await _ds.load();
    final voting = db.votings.firstWhere((v) => v.id == votingId);
    final mandatesById = {for (final m in db.mandates) m.id: m};

    final byDecision = <VoteDecision, List<CouncillorSummary>>{};
    for (final vote in db.votes.where((v) => v.votingId == votingId)) {
      final mandate = mandatesById[vote.mandateId];
      if (mandate == null) continue;
      byDecision.putIfAbsent(vote.decision, () => []).add(_summary(db, mandate));
    }
    for (final group in byDecision.values) {
      group.sort(_byName);
    }

    return VotingDetails(
      voting: voting,
      session: db.sessions.firstWhere((s) => s.id == voting.sessionId),
      resolution: db.resolutions.where((r) => r.id == voting.resolutionId).firstOrNull,
      byDecision: byDecision,
    );
  }

  @override
  Future<CouncillorStats> getCouncillorStats(
    String mandateId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final db = await _ds.load();
    final mandate = db.mandates.firstWhere((m) => m.id == mandateId);

    // Pozostali członkowie tego samego klubu w tej samej kadencji.
    final clubMates = mandate.partyId == null
        ? <String>{}
        : db.mandates
            .where((m) =>
                m.id != mandateId && m.partyId == mandate.partyId && m.termId == mandate.termId)
            .map((m) => m.id)
            .toSet();

    final decisions = <VoteDecision, int>{};
    var present = 0, total = 0;
    var clubAligned = 0, clubComparable = 0;
    var outcomeAligned = 0, outcomeComparable = 0;

    for (final (vote, voting) in _votesInRange(db, mandateId, from, to)) {
      final d = vote.decision;
      if (d == VoteDecision.unknown) continue; // brak danych ≠ nieobecność
      total++;
      decisions.update(d, (n) => n + 1, ifAbsent: () => 1);
      if (d == VoteDecision.absent) continue; // dalsze wskaźniki tylko dla obecnych
      present++;

      // Zgodność z wynikiem – tylko jednoznaczne „za”/„przeciw” i znany wynik.
      final isForOrAgainst = d == VoteDecision.forVote || d == VoteDecision.against;
      if (isForOrAgainst && voting.result != VotingResult.unknown) {
        outcomeComparable++;
        final matched = (d == VoteDecision.forVote) == (voting.result == VotingResult.adopted);
        if (matched) outcomeAligned++;
      }

      // Zgodność z klubem – większość wśród OBECNYCH kolegów z klubu.
      final clubMajority = _majority([
        for (final v in db.votes)
          if (v.votingId == voting.id && clubMates.contains(v.mandateId)) v.decision,
      ]);
      if (clubMajority != null) {
        clubComparable++;
        if (clubMajority == d) clubAligned++;
      }
    }

    return CouncillorStats(
      decisions: decisions,
      attendance: Ratio(present, total),
      clubAlignment: Ratio(clubAligned, clubComparable),
      outcomeAlignment: Ratio(outcomeAligned, outcomeComparable),
    );
  }

  /// Głosy mandatu (z ich głosowaniem) w zakresie dat, `to` włącznie.
  /// Wspólne dla historii i statystyk – obie MUSZĄ liczyć z tego samego zbioru.
  Iterable<(Vote, Voting)> _votesInRange(LocalDb db, String mandateId, DateTime from, DateTime to) sync* {
    final votingsById = {for (final v in db.votings) v.id: v};
    final toExclusive = DateTime(to.year, to.month, to.day).add(const Duration(days: 1));
    for (final vote in db.votes.where((v) => v.mandateId == mandateId)) {
      final voting = votingsById[vote.votingId];
      if (voting == null) continue;
      if (voting.votedAt.isBefore(from) || !voting.votedAt.isBefore(toExclusive)) continue;
      yield (vote, voting);
    }
  }

  /// Najczęstsza decyzja wśród obecnych (za/przeciw/wstrzymał się).
  /// null, gdy nikt nie był obecny albo jest remis – wtedy klub nie miał
  /// jednoznacznego stanowiska i głosowania nie liczymy.
  VoteDecision? _majority(List<VoteDecision> decisions) {
    final counts = <VoteDecision, int>{};
    for (final d in decisions) {
      if (d == VoteDecision.absent || d == VoteDecision.unknown) continue;
      counts.update(d, (n) => n + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) return null;
    final sorted = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    if (sorted.length > 1 && sorted[0].value == sorted[1].value) return null;
    return sorted.first.key;
  }

  /// Polski alfabet (nie kody Unicode); przy tym samym nazwisku – imię.
  static int _byName(CouncillorSummary a, CouncillorSummary b) {
    final byLast = comparePolish(a.person.lastName, b.person.lastName);
    return byLast != 0 ? byLast : comparePolish(a.person.firstName, b.person.firstName);
  }

  CouncillorSummary _summary(LocalDb db, Mandate m) => CouncillorSummary(
        person: db.persons.firstWhere((p) => p.id == m.personId),
        mandate: m,
        party: db.parties.where((p) => p.id == m.partyId).firstOrNull,
      );
}
