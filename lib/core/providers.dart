import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/datasources/local_json_datasource.dart';
import '../data/models/models.dart';
import '../data/repositories/council_repository.dart';
import '../data/repositories/local_council_repository.dart';

/// Jedyne miejsce, w którym decydujemy, skąd biorą się dane.
/// Przy przejściu na Supabase zmienimy TYLKO tę linijkę.
final councilRepositoryProvider = Provider<CouncilRepository>(
  (ref) => LocalCouncilRepository(LocalJsonDataSource()),
);

/// Aktualnie wybrane miasto. Na razie na sztywno Świnoujście –
/// w kroku z wyborem miasta (i freemium) wywołamy select(...).
class SelectedJurisdiction extends Notifier<String> {
  @override
  String build() => 'jur-swinoujscie';

  void select(String jurisdictionId) => state = jurisdictionId;
}

final selectedJurisdictionProvider =
    NotifierProvider<SelectedJurisdiction, String>(SelectedJurisdiction.new);

/// Pełny obiekt wybranego miasta (np. do tytułu ekranu).
final currentJurisdictionProvider = FutureProvider<Jurisdiction>((ref) async {
  final id = ref.watch(selectedJurisdictionProvider);
  final all = await ref.watch(councilRepositoryProvider).getJurisdictions();
  return all.firstWhere((j) => j.id == id);
});
