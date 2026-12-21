import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'topic.dart';

/// Gdzie zapisujemy ulubione tematy. Interfejs, a nie bezpośrednio
/// SharedPreferences: w testach podmieniamy go na wersję w pamięci,
/// a przy kontach użytkowników – na synchronizację z Supabase.
abstract interface class TopicsStorage {
  /// null = jeszcze nic nie zapisano (pierwsze uruchomienie).
  Future<List<Topic>?> load();

  Future<void> save(List<Topic> topics);
}

/// Zapis na telefonie. Całą listę trzymamy jako jeden JSON pod jednym kluczem –
/// tematów jest kilka-kilkanaście, więc to prostsze niż klucz na temat.
class SharedPreferencesTopicsStorage implements TopicsStorage {
  // „_v1” w kluczu: gdy kiedyś zmienimy format, nowa wersja nie pomyli się
  // ze starymi danymi i będzie mogła je przekonwertować.
  static const _key = 'favorite_topics_v1';

  // SharedPreferencesAsync – nowe API pakietu: każdy odczyt idzie do systemu,
  // bez cache'u w pamięci, który mógłby się rozjechać z dyskiem.
  final _prefs = SharedPreferencesAsync();

  @override
  Future<List<Topic>?> load() async {
    final raw = await _prefs.getString(_key);
    if (raw == null) return null;
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>().map(Topic.fromJson).toList();
  }

  @override
  Future<void> save(List<Topic> topics) =>
      _prefs.setString(_key, jsonEncode([for (final t in topics) t.toJson()]));
}

/// Wersja w pamięci – do testów (i jako przykład, jak łatwo podmienić zapis).
class InMemoryTopicsStorage implements TopicsStorage {
  InMemoryTopicsStorage([this._topics]);

  List<Topic>? _topics;

  @override
  Future<List<Topic>?> load() async => _topics;

  @override
  Future<void> save(List<Topic> topics) async => _topics = [...topics];
}
