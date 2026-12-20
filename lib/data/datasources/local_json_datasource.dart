import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/models.dart';

/// Wczytuje plik JSON z assets i trzyma go w pamięci jako "tabele".
/// Każda lista odpowiada jednej tabeli w PostgreSQL.
class LocalJsonDataSource {
  LocalJsonDataSource({this.assetPath = 'assets/data/swinoujscie.json'});

  final String assetPath;
  LocalDb? _cache;

  Future<LocalDb> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString(assetPath);
    _cache = LocalDb.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    return _cache!;
  }
}

class LocalDb {
  final List<Jurisdiction> jurisdictions;
  final List<Body> bodies;
  final List<Term> terms;
  final List<Party> parties;
  final List<Person> persons;
  final List<Mandate> mandates;
  final List<Committee> committees;
  final List<CommitteeMembership> committeeMemberships;
  final List<AssetDeclaration> assetDeclarations;
  final List<Session> sessions;
  final List<Resolution> resolutions;
  final List<Voting> votings;
  final List<Vote> votes;

  LocalDb({
    required this.jurisdictions,
    required this.bodies,
    required this.terms,
    required this.parties,
    required this.persons,
    required this.mandates,
    required this.committees,
    required this.committeeMemberships,
    required this.assetDeclarations,
    required this.sessions,
    required this.resolutions,
    required this.votings,
    required this.votes,
  });

  static List<T> _list<T>(Map<String, dynamic> j, String key, T Function(Map<String, dynamic>) f) =>
      ((j[key] as List?) ?? const []).cast<Map<String, dynamic>>().map(f).toList();

  factory LocalDb.fromJson(Map<String, dynamic> j) => LocalDb(
        jurisdictions: _list(j, 'jurisdictions', Jurisdiction.fromJson),
        bodies: _list(j, 'bodies', Body.fromJson),
        terms: _list(j, 'terms', Term.fromJson),
        parties: _list(j, 'parties', Party.fromJson),
        persons: _list(j, 'persons', Person.fromJson),
        mandates: _list(j, 'mandates', Mandate.fromJson),
        committees: _list(j, 'committees', Committee.fromJson),
        committeeMemberships: _list(j, 'committee_memberships', CommitteeMembership.fromJson),
        assetDeclarations: _list(j, 'asset_declarations', AssetDeclaration.fromJson),
        sessions: _list(j, 'sessions', Session.fromJson),
        resolutions: _list(j, 'resolutions', Resolution.fromJson),
        votings: _list(j, 'votings', Voting.fromJson),
        votes: _list(j, 'votes', Vote.fromJson),
      );
}
