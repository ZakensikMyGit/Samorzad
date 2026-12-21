import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jawny_samorzad/app.dart';
import 'package:jawny_samorzad/features/councillor_profile/councillor_profile_providers.dart';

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

  /// Otwiera profil Jana Przykładowego na wysokim "telefonie".
  Future<void> openJan(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: JawnySamorzadApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jan Przykładowy'));
    await tester.pumpAndSettle();
  }

  testWidgets('Profil: nagłówek i domyślna zakładka „Głosowania”', (tester) async {
    await openJan(tester);

    // Nagłówek – zawsze widoczny, nad zakładkami.
    expect(find.text('Profil radnego'), findsOneWidget);
    expect(find.text('Klub Radnych Przykładowy A'), findsOneWidget);
    expect(find.text('Mandat od 07.05.2024 · Okręg nr 1'), findsOneWidget);

    // Domyślny zakres = cały mandat → 3 głosowania, najnowsze pierwsze.
    expect(find.text('3 głosowania'), findsOneWidget);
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

  testWidgets('Zakładki „Statystyki” i „Szczegóły”', (tester) async {
    await openJan(tester);

    await tester.tap(find.text('Statystyki'));
    await tester.pumpAndSettle();
    expect(find.text('Obecność'), findsOneWidget);
    expect(find.text('67%'), findsWidgets); // zgodność z klubem 2/3 + segment „Za”

    // Drzewo semantyki (to, co czyta TalkBack/VoiceOver) jest w testach
    // domyślnie wyłączone – włączamy je na czas tego sprawdzenia.
    final semantics = tester.ensureSemantics();
    await tester.pump(); // drzewo semantyki buduje się w kolejnej klatce
    expect(
      find.bySemanticsLabel(RegExp(r'^Rozkład głosów: Za 2 \(67%\), Przeciw 1 \(33%\)$')),
      findsOneWidget,
    );
    semantics.dispose();

    await tester.tap(find.text('Szczegóły'));
    await tester.pumpAndSettle();
    expect(find.text('Komisja Budżetu i Finansów – przewodniczący/a'), findsOneWidget);
    expect(find.text('2024 – na początek kadencji'), findsOneWidget);
  });

  testWidgets('Karta głosowania → kto jak głosował → profil innego radnego', (tester) async {
    await openJan(tester);

    // Najnowsze głosowanie (XVIII sesja) jest pierwsze na liście.
    await tester.tap(find.text('W sprawie przyjęcia programu współpracy z organizacjami '
        'pozarządowymi na 2026 rok'));
    await tester.pumpAndSettle();

    expect(find.text('Głosowanie'), findsOneWidget); // tytuł AppBar
    expect(find.textContaining('Sesja XVIII · 25.09.2025'), findsOneWidget);
    expect(find.text('Za 19 · Przeciw 0 · Wstrzymało się 1 · Nieobecni 1'), findsOneWidget);
    expect(find.text('Imienne głosy w źródle: 4 z 21 radnych.'), findsOneWidget);

    // Grupy w kolejności palety; w grupie „Za” trzy osoby.
    expect(find.text('Wstrzymali się'), findsOneWidget);
    expect(find.text('Anna Testowa'), findsOneWidget);
    expect(find.text('Ewa Próbna'), findsOneWidget);

    // Nazwisko prowadzi do profilu tej osoby.
    await tester.tap(find.text('Ewa Próbna'));
    await tester.pumpAndSettle();
    expect(find.text('Profil radnego'), findsOneWidget);
    expect(find.text('Mandat od 07.05.2024 · Okręg nr 4'), findsOneWidget);
  });

  testWidgets('Wyszukiwarka zawęża listę; „Wyczyść filtry” ją przywraca', (tester) async {
    await openJan(tester);

    await tester.enterText(find.byType(TextField), 'parkowania');
    await tester.pumpAndSettle();
    expect(find.text('1 z 3 głosowań'), findsOneWidget);
    expect(
      find.text('Projekt uchwały w sprawie podwyższenia opłat za strefę płatnego parkowania'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'nie ma takiego tytułu');
    await tester.pumpAndSettle();
    expect(find.text('Brak głosowań pasujących do filtrów.'), findsOneWidget);

    await tester.tap(find.text('Wyczyść filtry'));
    await tester.pumpAndSettle();
    expect(find.text('3 głosowania'), findsOneWidget);
    // Stan z providera wraca też do pola tekstowego.
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
  });

  testWidgets('Wybrany zakres dat przetrwa przejście do „Szczegółów”', (tester) async {
    await openJan(tester);

    // Ustawiamy zakres tak, jak zrobiłby to kalendarz: przez provider.
    final container = ProviderScope.containerOf(tester.element(find.byType(TabBarView)));
    container.read(voteDateRangeProvider('mandate-001').notifier).setRange(
          DateTimeRange(start: DateTime(2025, 9, 1), end: DateTime(2025, 12, 31)),
        );
    await tester.pumpAndSettle();
    expect(find.text('1 głosowanie'), findsOneWidget);

    // „Szczegóły” nie obserwują zakresu. Bez _KeepAlive zakładka „Głosowania”
    // zniknęłaby z drzewa, provider autoDispose straciłby słuchaczy
    // i po powrocie zakres wróciłby do domyślnego (3 głosowania).
    await tester.tap(find.text('Szczegóły'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Głosowania'));
    await tester.pumpAndSettle();

    expect(find.text('1 głosowanie'), findsOneWidget);
    expect(find.text('01.09.2025 – 31.12.2025'), findsOneWidget);
  });
}
