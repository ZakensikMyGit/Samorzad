import '../models/models.dart';

/// Kontrakt, z którego korzystają ekrany. Ekrany NIE wiedzą, czy dane
/// pochodzą z pliku JSON, czy z Supabase – podmieniamy tylko implementację.
abstract interface class CouncilRepository {
  /// Miasta/jednostki dostępne w aplikacji (później filtrowane planem subskrypcji).
  Future<List<Jurisdiction>> getJurisdictions();

  /// Lista radnych bieżącej kadencji rady danej jednostki.
  Future<List<CouncillorSummary>> getCouncillors(String jurisdictionId);

  /// Dane do profilu (podstawowe + rozwijany panel).
  Future<CouncillorDetails> getCouncillorDetails(String mandateId);

  /// Historia głosowań mandatu, najnowsze pierwsze. Zakres dat włącznie.
  Future<List<VoteRecord>> getVoteHistory(
    String mandateId, {
    required DateTime from,
    required DateTime to,
  });

  /// Jedno głosowanie z imienną listą głosów wszystkich radnych.
  Future<VotingDetails> getVotingDetails(String votingId);

  /// Statystyki mandatu (obecność, rozkład decyzji, zgodność z klubem
  /// i z wynikiem) w tym samym zakresie dat co historia.
  Future<CouncillorStats> getCouncillorStats(
    String mandateId, {
    required DateTime from,
    required DateTime to,
  });
}
