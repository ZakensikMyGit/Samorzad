import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jawny_samorzad/app.dart';

void main() {
  // rootBundle zapamiętuje wczytane pliki MIĘDZY testami. Drugi test dostałby
  // Future z "zegara" pierwszego testu, którego już nikt nie przewija
  // → wieczne ładowanie i timeout pumpAndSettle. Czyścimy cache przed każdym testem.
  setUp(() => rootBundle.clear());

  testWidgets('Start aplikacji pokazuje listę radnych Świnoujścia', (tester) async {
    // Tak samo jak w main.dart: ProviderScope musi owijać aplikację.
    await tester.pumpWidget(const ProviderScope(child: JawnySamorzadApp()));

    // pumpAndSettle "przewija czas", aż skończą się animacje i Future
    // (wczytanie JSON-a z assets, providery).
    await tester.pumpAndSettle();

    expect(find.text('Radni – Świnoujście'), findsOneWidget);
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('Kliknięcie radnego otwiera profil z historią głosowań', (tester) async {
    // Wysoki "telefon", żeby pierwsze karty zmieściły się bez przewijania.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: JawnySamorzadApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jan Przykładowy'));
    await tester.pumpAndSettle();

    // Nagłówek
    expect(find.text('Profil radnego'), findsOneWidget);
    expect(find.text('Klub Radnych Przykładowy A'), findsOneWidget);
    expect(find.text('Mandat od 07.05.2024 · Okręg nr 1'), findsOneWidget);

    // Historia: domyślny zakres = cały mandat, więc wszystkie 3 głosowania.
    expect(find.text('Historia głosowań (3)'), findsOneWidget);
    // Najnowsze pierwsze → na górze uchwała z września 2025.
    expect(
      find.text('Za 19 · Przeciw 0 · Wstrzymało się 1 (20 głosujących)'),
      findsOneWidget,
    );

    // Streszczenie jest zwinięte, po kliknięciu się pokazuje.
    const summary = 'Roczny program określający zasady i priorytety współpracy '
        'miasta z NGO, w tym konkursy grantowe.';
    expect(find.text(summary), findsNothing);
    await tester.tap(find.text('Pokaż streszczenie').first);
    await tester.pumpAndSettle();
    expect(find.text(summary), findsOneWidget);
  });
}
