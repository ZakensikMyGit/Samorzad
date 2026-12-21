import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router.dart';

class JawnySamorzadApp extends ConsumerWidget {
  const JawnySamorzadApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Jawny Samorząd',
      debugShowCheckedModeBanner: false,
      // Polski dla wbudowanych elementów Material: kalendarz (nazwy miesięcy,
      // tydzień od poniedziałku, DD.MM.RRRR), "Anuluj"/"OK", podpowiedzi itp.
      // Delegaty bierzemy z material_ui (nie z flutter_localizations), bo
      // material_ui ma WŁASNE klasy Material – tłumaczenia muszą trafić do nich.
      locale: const Locale('pl'),
      supportedLocales: const [Locale('pl')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1565C0),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF1565C0),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
