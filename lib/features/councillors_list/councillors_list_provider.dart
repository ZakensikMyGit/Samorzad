import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/models/models.dart';

/// Lista radnych dla wybranego miasta.
/// ref.watch(selectedJurisdictionProvider) sprawia, że po zmianie miasta
/// lista sama się przeładuje – nie trzeba tego obsługiwać ręcznie.
final councillorsListProvider = FutureProvider<List<CouncillorSummary>>((ref) {
  final jurisdictionId = ref.watch(selectedJurisdictionProvider);
  final repo = ref.watch(councilRepositoryProvider);
  return repo.getCouncillors(jurisdictionId);
});
