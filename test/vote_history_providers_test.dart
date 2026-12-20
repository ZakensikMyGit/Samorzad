import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show DateTimeRange;

import 'package:jawny_samorzad/features/councillor_profile/councillor_profile_providers.dart';

void main() {
  // rootBundle potrzebuje zainicjalizowanego "silnika" Fluttera.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => rootBundle.clear());

  test('zmiana zakresu dat sama przelicza historię głosowań', () async {
    // ProviderContainer = ProviderScope bez widgetów. Idealny do testów logiki.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const mandateId = 'mandate-001';

    // listen zamiast read: providery są autoDispose, a bez słuchacza
    // zostałyby zwolnione między kolejnymi krokami testu.
    container.listen(voteHistoryProvider(mandateId), (_, _) {});

    // Domyślnie: cały mandat → 3 głosowania.
    expect(await container.read(voteHistoryProvider(mandateId).future), hasLength(3));

    // Wybór zakresu: tylko jesień 2025 → zostaje sesja XVIII.
    container.read(voteDateRangeProvider(mandateId).notifier).setRange(
          DateTimeRange(start: DateTime(2025, 9, 1), end: DateTime(2025, 12, 31)),
        );
    final autumn = await container.read(voteHistoryProvider(mandateId).future);
    expect(autumn.map((r) => r.voting.id), ['vot-003']);

    // Reset → znowu cały mandat.
    container.read(voteDateRangeProvider(mandateId).notifier).reset();
    expect(await container.read(voteHistoryProvider(mandateId).future), hasLength(3));
  });
}
