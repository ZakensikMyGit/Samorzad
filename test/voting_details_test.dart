import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:jawny_samorzad/data/datasources/local_json_datasource.dart';
import 'package:jawny_samorzad/data/models/models.dart';
import 'package:jawny_samorzad/data/repositories/local_council_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => rootBundle.clear());

  test('Szczegóły głosowania: radni pogrupowani wg decyzji, alfabetycznie', () async {
    final repo = LocalCouncilRepository(LocalJsonDataSource());
    final d = await repo.getVotingDetails('vot-002');

    expect(d.session.number, 'XII');
    expect(d.title, 'Projekt uchwały w sprawie podwyższenia opłat za strefę płatnego parkowania');

    String names(VoteDecision dec) => d.byDecision[dec]!.map((c) => c.person.fullName).join(', ');
    // „Próbna” przed „Przykładowy”: w polskim alfabecie ó < z (w Unicode odwrotnie).
    expect(names(VoteDecision.against), 'Ewa Próbna, Jan Przykładowy');
    expect(names(VoteDecision.forVote), 'Piotr Fikcyjny');
    expect(names(VoteDecision.absent), 'Anna Testowa');
    expect(d.byDecision.containsKey(VoteDecision.abstain), isFalse);

    // Dane fikcyjne mają imienne głosy tylko 4 radnych, a sumy – 21.
    expect(d.namedCount, 4);
    expect(d.expectedCount, 21);
  });
}
