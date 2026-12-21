import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jawny_samorzad/features/councillor_profile/councillor_profile_providers.dart';
import 'package:jawny_samorzad/features/topics/topic.dart';
import 'package:jawny_samorzad/features/topics/topic_edit_dialog.dart';
import 'package:jawny_samorzad/features/topics/topics_providers.dart';
import 'package:jawny_samorzad/features/topics/topics_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => rootBundle.clear());

  ProviderContainer containerWith(TopicsStorage storage) {
    final c = ProviderContainer(overrides: [topicsStorageProvider.overrideWithValue(storage)]);
    addTearDown(c.dispose);
    return c;
  }

  test('Topic.matches: którekolwiek słowo, bez polskich znaków i wielkości liter', () {
    const t = Topic(id: 't', name: 'Oświata', keywords: ['szkoł', 'przedszkol']);
    expect(t.matches('Uchwała w sprawie sieci SZKÓŁ podstawowych'), isTrue); // szkół ≈ szkoł
    expect(t.matches('Dotacja dla niepublicznego przedszkola'), isTrue);
    expect(t.matches('Zmiana budżetu miasta'), isFalse);
  });

  test('parseKeywords pomija puste i obcina spacje', () {
    expect(parseKeywords(' szkoł, ,przedszkol ,'), ['szkoł', 'przedszkol']);
  });

  test('pierwsze uruchomienie = gotowe tematy; pusta ZAPISANA lista zostaje pusta', () async {
    final storage = InMemoryTopicsStorage();
    final c = containerWith(storage);
    expect(await c.read(topicsProvider.future), Topic.defaults);

    for (final t in Topic.defaults) {
      await c.read(topicsProvider.notifier).remove(t.id);
    }
    expect(await storage.load(), isEmpty);

    // Nowe uruchomienie aplikacji z tym samym zapisem: nie podsuwamy gotowych.
    final again = containerWith(storage);
    expect(await again.read(topicsProvider.future), isEmpty);
  });

  test('add zapisuje temat; restore wstawia go z powrotem na to samo miejsce', () async {
    final storage = InMemoryTopicsStorage([]);
    final c = containerWith(storage);
    await c.read(topicsProvider.future);
    final n = c.read(topicsProvider.notifier);

    final a = await n.add(name: 'A', keywords: ['a']);
    final b = await n.add(name: 'B', keywords: ['b']);
    await n.remove(a.id);
    await n.restore(a, 0);

    expect((await storage.load())!.map((t) => t.id), [a.id, b.id]);
  });

  test('temat filtruje historię, a jego edycja działa od razu', () async {
    final c = containerWith(InMemoryTopicsStorage());
    const id = 'mandate-001';
    c.listen(filteredVoteHistoryProvider(id), (_, _) {});
    c.listen(topicsProvider, (_, _) {});
    await c.read(topicsProvider.future);
    await c.read(voteHistoryProvider(id).future);

    List<String> ids() => c.read(filteredVoteHistoryProvider(id)).requireValue.map((r) => r.voting.id).toList();

    c.read(voteHistoryFilterProvider(id).notifier).toggleTopic('default-budzet');
    expect(ids(), ['vot-001']); // „W sprawie zmiany budżetu…”

    // Filtr trzyma ID tematu, więc zmiana słów działa bez ponownego wyboru.
    final budget = Topic.defaults.firstWhere((t) => t.id == 'default-budzet');
    await c.read(topicsProvider.notifier).edit(budget.copyWith(keywords: ['parkowania']));
    expect(ids(), ['vot-002']);

    // Usunięty temat przestaje filtrować (zamiast pokazać pustą listę).
    await c.read(topicsProvider.notifier).remove('default-budzet');
    expect(ids(), hasLength(3));
  });
}
