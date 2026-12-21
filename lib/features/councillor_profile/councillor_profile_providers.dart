import 'package:flutter_riverpod/flutter_riverpod.dart';
// DateTimeRange to zwykła klasa danych z Material – tego samego typu
// zwraca showDateRangePicker, więc nie trzeba nic konwertować.
import 'package:material_ui/material_ui.dart' show DateTimeRange;

import '../../core/providers.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../topics/topic.dart';
import '../topics/topics_providers.dart';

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

/// Filtry listy głosowań (poza zakresem dat). Niemutowalna klasa – zmiana
/// filtra to NOWY obiekt, dzięki czemu Riverpod wie, że stan się zmienił.
class VoteHistoryFilter {
  const VoteHistoryFilter({
    this.query = '',
    this.decisions = const {},
    this.resolutionsOnly = false,
    this.topicId,
  });

  /// Tekst z wyszukiwarki; każde słowo musi wystąpić w tytule (bez polskich znaków).
  final String query;

  /// Pokazywane decyzje radnego. Pusty zbiór = wszystkie.
  final Set<VoteDecision> decisions;

  /// Tylko głosowania nad uchwałami (bez wniosków formalnych i porządku obrad).
  final bool resolutionsOnly;

  /// Wybrany ulubiony temat. Trzymamy ID, a nie obiekt [Topic]: gdy użytkownik
  /// zmieni słowa tematu, filtr od razu użyje nowej wersji.
  final String? topicId;

  bool get isActive =>
      query.trim().isNotEmpty || decisions.isNotEmpty || resolutionsOnly || topicId != null;

  // copyWith nie umie ustawić null („?? this.topicId” zostawiłoby stary temat),
  // dlatego temat zmieniamy osobną metodą [withTopic].
  VoteHistoryFilter copyWith({String? query, Set<VoteDecision>? decisions, bool? resolutionsOnly}) =>
      VoteHistoryFilter(
        query: query ?? this.query,
        decisions: decisions ?? this.decisions,
        resolutionsOnly: resolutionsOnly ?? this.resolutionsOnly,
        topicId: topicId,
      );

  VoteHistoryFilter withTopic(String? id) => VoteHistoryFilter(
        query: query,
        decisions: decisions,
        resolutionsOnly: resolutionsOnly,
        topicId: id,
      );

  /// Filtrowanie w pamięci, a nie nowe zapytanie do repozytorium: historia
  /// w wybranym zakresie dat jest już wczytana, a przefiltrowanie kilkuset
  /// elementów przy każdej literze trwa ułamek milisekundy.
  ///
  /// [topic] – rozwiązany z [topicId] przez provider (null = bez tematu
  /// albo temat został w międzyczasie usunięty).
  List<VoteRecord> apply(List<VoteRecord> records, {Topic? topic}) {
    if (!isActive) return records;
    final words = foldForSearch(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return [
      for (final r in records)
        if ((decisions.isEmpty || decisions.contains(r.decision)) &&
            (!resolutionsOnly || r.isResolutionVote) &&
            (topic == null || topic.matches(r.title)) &&
            (words.isEmpty || _containsAll(foldForSearch(r.title), words)))
          r,
    ];
  }

  static bool _containsAll(String text, List<String> words) => words.every(text.contains);
}

class VoteHistoryFilterNotifier extends Notifier<VoteHistoryFilter> {
  VoteHistoryFilterNotifier(this.mandateId);

  final String mandateId;

  @override
  VoteHistoryFilter build() => const VoteHistoryFilter();

  void setQuery(String query) => state = state.copyWith(query: query);

  void toggleDecision(VoteDecision d) {
    final next = {...state.decisions};
    if (!next.remove(d)) next.add(d);
    state = state.copyWith(decisions: next);
  }

  void setResolutionsOnly(bool value) => state = state.copyWith(resolutionsOnly: value);

  /// Kliknięcie wybranego tematu jeszcze raz go odznacza.
  void toggleTopic(String id) => state = state.withTopic(state.topicId == id ? null : id);

  /// Wybór z ekranu „Moje tematy” – zawsze włącza (bez odznaczania).
  void selectTopic(String id) => state = state.withTopic(id);

  void clear() => state = const VoteHistoryFilter();
}

final voteHistoryFilterProvider = NotifierProvider.autoDispose
    .family<VoteHistoryFilterNotifier, VoteHistoryFilter, String>(VoteHistoryFilterNotifier.new);

/// Historia po filtrach. Zwykły Provider (nie FutureProvider) – nic tu nie
/// czekamy, tylko przekształcamy AsyncValue. `whenData` zachowuje stan
/// ładowania i błędu, więc ekran nadal pokaże pasek przy przeładowaniu.
///
/// Statystyki celowo NIE korzystają z filtrów: „Obecność” nie może zmieniać
/// się od tego, co ktoś wpisał w wyszukiwarkę. Filtruje tylko lista.
final filteredVoteHistoryProvider =
    Provider.autoDispose.family<AsyncValue<List<VoteRecord>>, String>((ref, mandateId) {
  final filter = ref.watch(voteHistoryFilterProvider(mandateId));
  final topics = ref.watch(topicsProvider).value ?? const <Topic>[];
  final topic = topics.where((t) => t.id == filter.topicId).firstOrNull;
  return ref.watch(voteHistoryProvider(mandateId)).whenData((l) => filter.apply(l, topic: topic));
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
