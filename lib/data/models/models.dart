import 'enums.dart';

export 'enums.dart';

/// Modele 1:1 z tabelami bazy (snake_case w JSON, camelCase w Dart).
/// Na tym etapie ręczne fromJson – bez generatorów kodu, żeby było prosto.
/// Później można przejść na `freezed` + `json_serializable` bez zmiany JSON-a.

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

class Jurisdiction {
  final String id;
  final String name;
  final JurisdictionLevel level;
  final String? teryt;
  final String? parentId;
  final bool isActive;

  const Jurisdiction({
    required this.id,
    required this.name,
    required this.level,
    this.teryt,
    this.parentId,
    this.isActive = true,
  });

  factory Jurisdiction.fromJson(Map<String, dynamic> j) => Jurisdiction(
        id: j['id'],
        name: j['name'],
        level: JurisdictionLevel.fromJson(j['level']),
        teryt: j['teryt'],
        parentId: j['parent_id'],
        isActive: j['is_active'] ?? true,
      );
}

class Body {
  final String id;
  final String jurisdictionId;
  final String name;
  final BodyType type;
  final int? seats;
  final String? bipUrl;
  final String? esesjaUrl;

  const Body({
    required this.id,
    required this.jurisdictionId,
    required this.name,
    required this.type,
    this.seats,
    this.bipUrl,
    this.esesjaUrl,
  });

  factory Body.fromJson(Map<String, dynamic> j) => Body(
        id: j['id'],
        jurisdictionId: j['jurisdiction_id'],
        name: j['name'],
        type: BodyType.fromJson(j['body_type']),
        seats: j['seats'],
        bipUrl: j['bip_url'],
        esesjaUrl: j['esesja_url'],
      );
}

class Term {
  final String id;
  final String bodyId;
  final String name;
  final DateTime startDate;
  final DateTime? endDate;

  const Term({
    required this.id,
    required this.bodyId,
    required this.name,
    required this.startDate,
    this.endDate,
  });

  factory Term.fromJson(Map<String, dynamic> j) => Term(
        id: j['id'],
        bodyId: j['body_id'],
        name: j['name'],
        startDate: _date(j['start_date'])!,
        endDate: _date(j['end_date']),
      );
}

class Party {
  final String id;
  final String name;
  final String? shortName;
  final String? colorHex;

  const Party({required this.id, required this.name, this.shortName, this.colorHex});

  factory Party.fromJson(Map<String, dynamic> j) => Party(
        id: j['id'],
        name: j['name'],
        shortName: j['short_name'],
        colorHex: j['color_hex'],
      );
}

/// Osoba – niezależna od kadencji. Ta sama osoba może mieć wiele mandatów
/// (np. radna miasta, potem posłanka) – dlatego mandat to osobna encja.
class Person {
  final String id;
  final String firstName;
  final String lastName;
  final String? photoUrl;
  final String? bio;
  final String? email;
  final String? phone;

  const Person({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.photoUrl,
    this.bio,
    this.email,
    this.phone,
  });

  String get fullName => '$firstName $lastName';

  factory Person.fromJson(Map<String, dynamic> j) => Person(
        id: j['id'],
        firstName: j['first_name'],
        lastName: j['last_name'],
        photoUrl: j['photo_url'],
        bio: j['bio'],
        email: j['email'],
        phone: j['phone'],
      );
}

/// Mandat = osoba w konkretnej kadencji konkretnego organu.
/// Głosy są przypięte do mandatu, nie do osoby.
class Mandate {
  final String id;
  final String personId;
  final String termId;
  final String? partyId;
  final String? electoralDistrict;
  final DateTime startDate;
  final DateTime? endDate;
  final String role;

  const Mandate({
    required this.id,
    required this.personId,
    required this.termId,
    this.partyId,
    this.electoralDistrict,
    required this.startDate,
    this.endDate,
    this.role = 'councillor',
  });

  bool get isActive => endDate == null || endDate!.isAfter(DateTime.now());

  factory Mandate.fromJson(Map<String, dynamic> j) => Mandate(
        id: j['id'],
        personId: j['person_id'],
        termId: j['term_id'],
        partyId: j['party_id'],
        electoralDistrict: j['electoral_district'],
        startDate: _date(j['start_date'])!,
        endDate: _date(j['end_date']),
        role: j['role'] ?? 'councillor',
      );
}

class Committee {
  final String id;
  final String bodyId;
  final String? termId;
  final String name;

  const Committee({required this.id, required this.bodyId, this.termId, required this.name});

  factory Committee.fromJson(Map<String, dynamic> j) => Committee(
        id: j['id'],
        bodyId: j['body_id'],
        termId: j['term_id'],
        name: j['name'],
      );
}

class CommitteeMembership {
  final String mandateId;
  final String committeeId;
  final String role;

  const CommitteeMembership({required this.mandateId, required this.committeeId, this.role = 'member'});

  factory CommitteeMembership.fromJson(Map<String, dynamic> j) => CommitteeMembership(
        mandateId: j['mandate_id'],
        committeeId: j['committee_id'],
        role: j['role'] ?? 'member',
      );
}

class AssetDeclaration {
  final String id;
  final String mandateId;
  final int year;
  final String kind;
  final String url;

  const AssetDeclaration({
    required this.id,
    required this.mandateId,
    required this.year,
    required this.kind,
    required this.url,
  });

  factory AssetDeclaration.fromJson(Map<String, dynamic> j) => AssetDeclaration(
        id: j['id'],
        mandateId: j['mandate_id'],
        year: j['year'],
        kind: j['kind'],
        url: j['url'],
      );
}

class Session {
  final String id;
  final String termId;
  final String? number;
  final DateTime date;
  final String? sourceUrl;

  const Session({required this.id, required this.termId, this.number, required this.date, this.sourceUrl});

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'],
        termId: j['term_id'],
        number: j['number'],
        date: _date(j['date'])!,
        sourceUrl: j['source_url'],
      );
}

class Resolution {
  final String id;
  final String bodyId;
  final String? number; // null = projekt, który nie dostał numeru (np. odrzucony)
  final String title;
  final String? summary;
  final String? sourceUrl;

  const Resolution({
    required this.id,
    required this.bodyId,
    this.number,
    required this.title,
    this.summary,
    this.sourceUrl,
  });

  factory Resolution.fromJson(Map<String, dynamic> j) => Resolution(
        id: j['id'],
        bodyId: j['body_id'],
        number: j['number'],
        title: j['title'],
        summary: j['summary'],
        sourceUrl: j['source_url'],
      );
}

/// Jedno głosowanie. Uchwała może mieć kilka głosowań (poprawki, całość),
/// dlatego Voting jest osobną encją. Sumy głosów trzymamy wprost ze źródła
/// (eSesja), bo nie zawsze będziemy mieć głosy imienne wszystkich radnych.
class Voting {
  final String id;
  final String sessionId;
  final String? resolutionId;
  final String subject;
  final DateTime votedAt;
  final int votesFor;
  final int votesAgainst;
  final int votesAbstain;
  final int votesAbsent;
  final VotingResult result;
  final String? sourceUrl;

  const Voting({
    required this.id,
    required this.sessionId,
    this.resolutionId,
    required this.subject,
    required this.votedAt,
    required this.votesFor,
    required this.votesAgainst,
    required this.votesAbstain,
    required this.votesAbsent,
    required this.result,
    this.sourceUrl,
  });

  int get votesCast => votesFor + votesAgainst + votesAbstain;

  factory Voting.fromJson(Map<String, dynamic> j) => Voting(
        id: j['id'],
        sessionId: j['session_id'],
        resolutionId: j['resolution_id'],
        subject: j['subject'],
        votedAt: _date(j['voted_at'])!,
        votesFor: j['votes_for'] ?? 0,
        votesAgainst: j['votes_against'] ?? 0,
        votesAbstain: j['votes_abstain'] ?? 0,
        votesAbsent: j['votes_absent'] ?? 0,
        result: VotingResult.fromJson(j['result']),
        sourceUrl: j['source_url'],
      );
}

class Vote {
  final String votingId;
  final String mandateId;
  final VoteDecision decision;

  const Vote({required this.votingId, required this.mandateId, required this.decision});

  factory Vote.fromJson(Map<String, dynamic> j) => Vote(
        votingId: j['voting_id'],
        mandateId: j['mandate_id'],
        decision: VoteDecision.fromJson(j['decision']),
      );
}

// ───────────── Modele widoku (składane w repozytorium dla ekranów) ─────────────

/// Wiersz na liście radnych i nagłówek profilu.
class CouncillorSummary {
  final Person person;
  final Mandate mandate;
  final Party? party;

  const CouncillorSummary({required this.person, required this.mandate, this.party});
}

/// Rozwijany panel szczegółów na profilu.
class CouncillorDetails {
  final CouncillorSummary summary;
  final List<(Committee, String role)> committees;
  final List<AssetDeclaration> declarations;

  const CouncillorDetails({
    required this.summary,
    required this.committees,
    required this.declarations,
  });
}

/// Pojedynczy element listy „Historia głosowań”.
class VoteRecord {
  final Voting voting;
  final Resolution? resolution;
  final VoteDecision decision;

  const VoteRecord({required this.voting, this.resolution, required this.decision});

  String get title => resolution?.title ?? voting.subject;
  String? get sourceUrl => voting.sourceUrl ?? resolution?.sourceUrl;

  /// Głosowanie nad uchwałą (a nie wniosek formalny, poprawka czy porządek obrad).
  /// Z powiązaną uchwałą – na pewno; bez niej rozpoznajemy po tytule z BIP,
  /// który zaczyna się od „[nr punktu.] Podjęcie uchwały…” albo
  /// „Głosowanie nad podjęciem uchwały…”. „Wprowadzenie do porządku obrad
  /// projektu uchwały” to NIE jest głosowanie nad uchwałą – tylko nad porządkiem.
  bool get isResolutionVote => resolution != null || _resolutionSubject.hasMatch(voting.subject);

  static final _resolutionSubject = RegExp(r'^\s*(\d+\.\s*)?(głosowanie nad\s+)?podjęci\w* uchwał', caseSensitive: false);
}

/// Ekran jednego głosowania: wynik i jak głosował każdy radny.
class VotingDetails {
  final Voting voting;
  final Session session;
  final Resolution? resolution;

  /// Radni z imiennym głosem, pogrupowani wg decyzji; w grupie alfabetycznie.
  final Map<VoteDecision, List<CouncillorSummary>> byDecision;

  const VotingDetails({required this.voting, required this.session, this.resolution, required this.byDecision});

  String get title => resolution?.title ?? voting.subject;
  String? get sourceUrl => voting.sourceUrl ?? resolution?.sourceUrl;

  /// Ile osób ma imienny głos – do porównania z sumami ze źródła.
  int get namedCount => byDecision.values.fold(0, (a, l) => a + l.length);

  /// Uprawnieni wg sum ze źródła (głosujący + nieobecni).
  int get expectedCount => voting.votesCast + voting.votesAbsent;
}

/// Ułamek „part z whole”. Trzymamy obie liczby, a nie sam procent,
/// bo „100%” z 1 głosowania to co innego niż „100%” z 200 – UI pokazuje obie.
class Ratio {
  final int part;
  final int whole;

  const Ratio(this.part, this.whole);

  /// null = nie ma z czego liczyć (np. brak porównywalnych głosowań).
  double? get value => whole == 0 ? null : part / whole;
}

/// Statystyki radnego w wybranym zakresie dat.
/// Definicje są celowo jawne – to aplikacja o transparentności,
/// więc sposób liczenia też musi dać się wytłumaczyć użytkownikowi.
class CouncillorStats {
  /// Liczba głosowań każdego rodzaju (bez `unknown`).
  final Map<VoteDecision, int> decisions;

  /// Obecność: głosowania z decyzją inną niż „nieobecny” / wszystkie.
  final Ratio attendance;

  /// Zgodność z większością własnego klubu (bez tego radnego).
  /// Liczone tylko gdy radny był obecny, a klub miał jednoznaczną większość.
  final Ratio clubAlignment;

  /// Zgodność z wynikiem: „za” + przyjęta albo „przeciw” + odrzucona.
  /// „Wstrzymał się” nie wchodzi do mianownika – nie jest ani za, ani przeciw.
  final Ratio outcomeAlignment;

  const CouncillorStats({
    required this.decisions,
    required this.attendance,
    required this.clubAlignment,
    required this.outcomeAlignment,
  });

  int get total => decisions.values.fold(0, (a, b) => a + b);
}
