import '../../core/utils/formatters.dart';

/// Ulubiony temat użytkownika, np. „Oświata” = szkoł, przedszkol, nauczyc…
///
/// To dane UŻYTKOWNIKA, nie rady – dlatego żyją poza models.dart (który
/// odpowiada 1:1 schematowi SQL danych publicznych). Przy kontach w Supabase
/// trafią do osobnej tabeli, np. user_topics.
class Topic {
  const Topic({required this.id, required this.name, required this.keywords});

  final String id;
  final String name;

  /// Słowa (lub ich początki). Głosowanie pasuje, gdy tytuł zawiera
  /// KTÓREKOLWIEK z nich – w tytułach z BIP ta sama sprawa bywa opisana
  /// różnymi słowami („szkoła”, „przedszkole”, „nauczyciele”).
  final List<String> keywords;

  bool matches(String title) {
    final folded = foldForSearch(title);
    return keywords.any((k) => folded.contains(foldForSearch(k)));
  }

  Topic copyWith({String? name, List<String>? keywords}) =>
      Topic(id: id, name: name ?? this.name, keywords: keywords ?? this.keywords);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'keywords': keywords};

  factory Topic.fromJson(Map<String, dynamic> j) => Topic(
        id: j['id'] as String,
        name: j['name'] as String,
        keywords: (j['keywords'] as List).cast<String>(),
      );

  /// Gotowe tematy przy pierwszym uruchomieniu. Słowa dobrane na prawdziwych
  /// tytułach z BIP – to POCZĄTKI słów, a porównanie idzie bez ogonków,
  /// więc „szkoł” łapie „szkoła”, „szkół” i „szkolnictwo”.
  static const defaults = [
    Topic(id: 'default-oswiata', name: 'Oświata', keywords: [
      'oświat', 'szkoł', 'przedszkol', 'nauczyc', 'żłob', 'uczni', //
    ]),
    Topic(id: 'default-drogi', name: 'Parkowanie i drogi', keywords: [
      'parkow', 'drog', 'ulic', 'komunikac', 'autobus', //
    ]),
    Topic(id: 'default-budzet', name: 'Budżet i finanse', keywords: [
      'budżet', 'prognoz', 'podatk', //
    ]),
    Topic(id: 'default-mieszkania', name: 'Mieszkania i nieruchomości', keywords: [
      'mieszka', 'nieruchomo', 'dzierżaw', 'najm', //
    ]),
  ];
}
