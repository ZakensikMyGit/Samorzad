import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/models/models.dart';

/// Szczegóły jednego głosowania.
///
/// family – osobna instancja dla każdego votingId,
/// autoDispose – po zamknięciu ekranu dane są zwalniane (przy setkach
/// głosowań nie chcemy trzymać w pamięci każdego odwiedzonego).
final votingDetailsProvider = FutureProvider.autoDispose
    .family<VotingDetails, String>((ref, votingId) {
      return ref.watch(councilRepositoryProvider).getVotingDetails(votingId);
    });
