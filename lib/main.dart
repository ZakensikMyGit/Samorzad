import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  // ProviderScope to "magazyn" wszystkich providerów Riverpoda.
  // Musi owijać całą aplikację, inaczej ref.watch(...) nie zadziała.
  runApp(const ProviderScope(child: JawnySamorzadApp()));
}
