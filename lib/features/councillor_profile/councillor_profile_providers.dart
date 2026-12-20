import 'package:flutter_riverpod/flutter_riverpod.dart';
// DateTimeRange to zwykła klasa danych z Material – tego samego typu
// zwraca showDateRangePicker, więc nie trzeba nic konwertować.
import 'package:material_ui/material_ui.dart' show DateTimeRange;

import '../../core/providers.dart';
import '../../data/models/models.dart';

// Wszystkie providery profilu są:
//  • .family – osobna instancja dla każdego mandatId (profil A i B nie mieszają stanu),
//  • .autoDispose – po wyjściu z ekranu stan jest zwalniany, więc przy ponownym
//    wejściu filtr dat wraca do domyślnego, a pamięć nie rośnie przy przeglądaniu
//    wielu radnych.

/// Dane nagłówka i panelu „Szczegóły”.
final councillorDetailsProvider =
    FutureProvider.autoDispose.family<CouncillorDetails, String>((ref, mandateId) {
  return ref.watch(councilRepositoryProvider).getCouncillorDetails(mandateId);
});

/// Zakres dat WYBRANY przez użytkownika. `null` = „domyślny”
/// (od początku mandatu do dziś).
///
/// Dlaczego null, a nie od razu DateTimeRange? Domyślny początek zależy od
/// daty objęcia mandatu, a ta przychodzi asynchronicznie z repozytorium.
/// Notifier (synchroniczny) nie musi więc czekać na dane – „domyślność”
/// rozwiązuje [effectiveVoteDateRangeProvider].
class VoteDateRangeNotifier extends Notifier<DateTimeRange?> {
  // Riverpod 3: argument rodziny trafia przez konstruktor.
  VoteDateRangeNotifier(this.mandateId);

  final String mandateId;

  @override
  DateTimeRange? build() => null;

  void setRange(DateTimeRange range) => state = range;

  void reset() => state = null;
}

final voteDateRangeProvider = NotifierProvider.autoDispose
    .family<VoteDateRangeNotifier, DateTimeRange?, String>(VoteDateRangeNotifier.new);

/// Zakres, który faktycznie obowiązuje: wybrany przez użytkownika albo domyślny.
final effectiveVoteDateRangeProvider =
    FutureProvider.autoDispose.family<DateTimeRange, String>((ref, mandateId) async {
  final custom = ref.watch(voteDateRangeProvider(mandateId));
  if (custom != null) return custom;

  // `.future` – czekamy na dane szczegółów; to ten sam (zcache'owany) provider,
  // którego używa ekran, więc repozytorium nie jest pytane drugi raz.
  final details = await ref.watch(councillorDetailsProvider(mandateId).future);
  final now = DateTime.now();
  return DateTimeRange(
    start: details.summary.mandate.startDate,
    end: DateTime(now.year, now.month, now.day),
  );
});

/// Historia głosowań w obowiązującym zakresie. Zmiana zakresu
/// → effectiveVoteDateRangeProvider się przelicza → ten provider też
/// → lista na ekranie przeładowuje się sama.
final voteHistoryProvider =
    FutureProvider.autoDispose.family<List<VoteRecord>, String>((ref, mandateId) async {
  // ref.watch PRZED pierwszym await – po await provider mógł już zostać
  // unieważniony, więc wszystkie zależności zbieramy na początku.
  final repo = ref.watch(councilRepositoryProvider);
  final range = await ref.watch(effectiveVoteDateRangeProvider(mandateId).future);
  return repo.getVoteHistory(mandateId, from: range.start, to: range.end);
});

/// Statystyki w tym samym zakresie co historia – jeden filtr dat steruje oboma.
/// Osobny provider (a nie liczenie z voteHistoryProvider w UI), bo zgodność
/// z klubem wymaga głosów INNYCH radnych, których historia nie zawiera.
final councillorStatsProvider =
    FutureProvider.autoDispose.family<CouncillorStats, String>((ref, mandateId) async {
  final repo = ref.watch(councilRepositoryProvider);
  final range = await ref.watch(effectiveVoteDateRangeProvider(mandateId).future);
  return repo.getCouncillorStats(mandateId, from: range.start, to: range.end);
});
