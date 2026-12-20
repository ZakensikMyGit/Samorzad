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
      ..sort((a, b) => a.person.lastName.compareTo(b.person.lastName));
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
    final votingsById = {for (final v in db.votings) v.id: v};
    final resolutionsById = {for (final r in db.resolutions) r.id: r};
    final toInclusive = DateTime(to.year, to.month, to.day).add(const Duration(days: 1));

    final records = <VoteRecord>[];
    for (final vote in db.votes.where((v) => v.mandateId == mandateId)) {
      final voting = votingsById[vote.votingId];
      if (voting == null) continue;
      if (voting.votedAt.isBefore(from) || !voting.votedAt.isBefore(toInclusive)) continue;
      records.add(VoteRecord(
        voting: voting,
        resolution: resolutionsById[voting.resolutionId],
        decision: vote.decision,
      ));
    }
    records.sort((a, b) => b.voting.votedAt.compareTo(a.voting.votedAt));
    return records;
  }

  CouncillorSummary _summary(LocalDb db, Mandate m) => CouncillorSummary(
        person: db.persons.firstWhere((p) => p.id == m.personId),
        mandate: m,
        party: db.parties.where((p) => p.id == m.partyId).firstOrNull,
      );
}
