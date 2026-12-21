import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jawny_samorzad/app.dart';
import 'package:jawny_samorzad/features/topics/topics_providers.dart';
import 'package:jawny_samorzad/features/topics/topics_storage.dart';

/// Aplikacja do testów widgetów. W testach nie ma prawdziwego
/// shared_preferences (to wtyczka natywna), więc tematy trzymamy w pamięci.
/// Każde wywołanie = nowa, pusta pamięć -> testy nie wpływają na siebie.
Widget testApp({TopicsStorage? topics}) => ProviderScope(
      overrides: [topicsStorageProvider.overrideWithValue(topics ?? InMemoryTopicsStorage())],
      child: const JawnySamorzadApp(),
    );
