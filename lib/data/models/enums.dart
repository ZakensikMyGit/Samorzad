/// Wszystkie enumy mapują się na wartości tekstowe w JSON/PostgreSQL.
/// Nieznana wartość z bazy (np. nowy typ dodany na backendzie) nie wywala
/// aplikacji – trafia do wartości `unknown`.
library;

enum JurisdictionLevel {
  municipality, // gmina / miasto na prawach powiatu
  county, // powiat
  voivodeship, // województwo (sejmik)
  national, // Sejm / Senat
  unknown;

  static JurisdictionLevel fromJson(String? v) =>
      values.firstWhere((e) => e.name == v, orElse: () => unknown);
}

enum BodyType {
  cityCouncil('city_council'),
  regionalAssembly('regional_assembly'),
  sejm('sejm'),
  senate('senate'),
  unknown('unknown');

  const BodyType(this.json);
  final String json;

  static BodyType fromJson(String? v) =>
      values.firstWhere((e) => e.json == v, orElse: () => unknown);
}

enum VoteDecision {
  forVote('for', 'Za'),
  against('against', 'Przeciw'),
  abstain('abstain', 'Wstrzymał(a) się'),
  absent('absent', 'Nieobecny/a'),
  unknown('unknown', 'Brak danych');

  const VoteDecision(this.json, this.label);
  final String json;
  final String label;

  static VoteDecision fromJson(String? v) =>
      values.firstWhere((e) => e.json == v, orElse: () => unknown);
}

enum VotingResult {
  adopted('adopted', 'Przyjęta'),
  rejected('rejected', 'Odrzucona'),
  unknown('unknown', 'Nieznany');

  const VotingResult(this.json, this.label);
  final String json;
  final String label;

  static VotingResult fromJson(String? v) =>
      values.firstWhere((e) => e.json == v, orElse: () => unknown);
}
