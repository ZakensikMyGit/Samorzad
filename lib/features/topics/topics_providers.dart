import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'topic.dart';
import 'topics_storage.dart';

/// Implementacja zapisu – w testach nadpisywana przez
/// `topicsStorageProvider.overrideWithValue(InMemoryTopicsStorage())`.
final topicsStorageProvider = Provider<TopicsStorage>((ref) => SharedPreferencesTopicsStorage());

/// Ulubione tematy użytkownika.
///
/// AsyncNotifier, bo stan startowy przychodzi z dysku (asynchronicznie),
/// a potem zmieniamy go metodami add/update/remove.
/// BEZ autoDispose: to globalne ustawienia, używane na wielu ekranach.
class TopicsNotifier extends AsyncNotifier<List<Topic>> {
  TopicsStorage get _storage => ref.read(topicsStorageProvider);

  @override
  Future<List<Topic>> build() async {
    final stored = await ref.watch(topicsStorageProvider).load();
    // Pierwsze uruchomienie: gotowe tematy, żeby funkcja nie była „pusta”.
    // Pusta lista ZAPISANA przez użytkownika (usunął wszystko) to co innego
    // niż brak zapisu – wtedy niczego nie podsuwamy.
    return stored ?? Topic.defaults;
  }

  /// Zwraca nowy temat – wywołujący może go od razu wybrać w filtrze.
  Future<Topic> add({required String name, required List<String> keywords}) async {
    // Czas w mikrosekundach jako id – wystarczy do rozróżnienia tematów
    // jednego użytkownika, bez pakietu do UUID.
    final topic = Topic(id: 'user-${DateTime.now().microsecondsSinceEpoch}', name: name, keywords: keywords);
    await _update((topics) => [...topics, topic]);
    return topic;
  }

  Future<void> edit(Topic topic) =>
      _update((topics) => [for (final t in topics) t.id == topic.id ? topic : t]);

  Future<void> remove(String id) => _update((topics) => [for (final t in topics) if (t.id != id) t]);

  /// „Cofnij” po usunięciu: ten sam temat (to samo id) na tym samym miejscu.
  Future<void> restore(Topic topic, int index) =>
      _update((topics) => [...topics]..insert(index.clamp(0, topics.length), topic));

  /// Najpierw stan w UI (natychmiastowa reakcja), potem zapis na dysk.
  Future<void> _update(List<Topic> Function(List<Topic>) change) async {
    final current = await future;
    final next = change(current);
    state = AsyncData(next);
    await _storage.save(next);
  }
}

final topicsProvider = AsyncNotifierProvider<TopicsNotifier, List<Topic>>(TopicsNotifier.new);
