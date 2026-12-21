import 'package:material_ui/material_ui.dart';

/// 2024-05-07 -> "07.05.2024". Bez pakietu intl, bo na razie tyle wystarczy.
String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// "#1565C0" -> Color. Zwraca null przy błędnym formacie zamiast wywalać aplikację.
Color? colorFromHex(String? hex) {
  if (hex == null) return null;
  final cleaned = hex.replaceFirst('#', '');
  if (cleaned.length != 6) return null;
  final value = int.tryParse(cleaned, radix: 16);
  return value == null ? null : Color(0xFF000000 | value);
}

// Role i rodzaje dokumentów są w bazie zwykłym tekstem (nie enumem), bo lista
// może rosnąć przy nowych źródłach (Sejm, sejmik). Nieznaną wartość pokazujemy
// surową zamiast wywalać aplikację. Formy z „/a” – nie znamy płci osoby.

/// Rola w radzie (mandates.role). null = zwykły radny (nie pokazujemy nic).
String? mandateRoleLabel(String role) => switch (role) {
      'councillor' => null,
      'chair' => 'Przewodniczący/a Rady',
      'vice_chair' => 'Wiceprzewodniczący/a Rady',
      _ => role,
    };

/// Rola w komisji (committee_memberships.role).
String committeeRoleLabel(String role) => switch (role) {
      'chair' => 'przewodniczący/a',
      'vice_chair' => 'wiceprzewodniczący/a',
      'member' => 'członek/członkini',
      _ => role,
    };

/// Rodzaj oświadczenia majątkowego (asset_declarations.kind).
String declarationKindLabel(String kind) => switch (kind) {
      'initial' => 'na początek kadencji',
      'annual' => 'roczne',
      'final' => 'na koniec kadencji',
      _ => kind,
    };

// Polski porządek alfabetyczny. String.compareTo porównuje kody Unicode,
// a tam „ó” (U+00F3), „ł”, „ś”, „ż” są ZA „z” – więc „Próbna” trafiłaby za
// „Przykładowy”, a „Łukasik” na sam koniec listy.
const _polishAlphabet = 'aąbcćdeęfghijklłmnńoóprsśtuvwxyzźż';

/// Porównuje teksty według polskiego alfabetu, bez rozróżniania wielkości liter.
/// Znaki spoza alfabetu (cyfry, łącznik w nazwiskach dwuczłonowych)
/// idą przed literami, w kolejności Unicode.
int comparePolish(String a, String b) {
  final x = a.toLowerCase(), y = b.toLowerCase();
  for (var i = 0; i < x.length && i < y.length; i++) {
    final cmp = _polishKey(x[i]).compareTo(_polishKey(y[i]));
    if (cmp != 0) return cmp;
  }
  return x.length.compareTo(y.length);
}

int _polishKey(String ch) {
  final i = _polishAlphabet.indexOf(ch);
  // Litery dostają wartości ponad zakresem znaków ASCII spoza alfabetu.
  return i >= 0 ? 0x10000 + i : ch.codeUnitAt(0);
}

/// Mianownik: 1 głosowanie, 2–4 głosowania, 5–21 głosowań, 22–24 głosowania…
/// (12–14 to wyjątek: „głosowań”).
String votingsCount(int n) {
  final lastTwo = n % 100, last = n % 10;
  final form = n == 1
      ? 'głosowanie'
      : (last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14))
          ? 'głosowania'
          : 'głosowań';
  return '$n $form';
}

/// Dopełniacz, po „z”/„w”: „2 z 3 głosowań”, „1 z 1 głosowania”.
/// Wszystkie formy to „głosowań”, poza 1 („głosowania”).
String votingsCountGenitive(int n) => n == 1 ? '1 głosowania' : '$n głosowań';

const _diacritics = {
  'ą': 'a', 'ć': 'c', 'ę': 'e', 'ł': 'l', 'ń': 'n', //
  'ó': 'o', 'ś': 's', 'ź': 'z', 'ż': 'z',
};

/// Tekst do porównań w wyszukiwarce: małe litery, bez polskich znaków.
/// Na telefonie łatwiej wpisać „budzet” niż „budżet” – oba mają się znaleźć.
String foldForSearch(String s) {
  final lower = s.toLowerCase();
  final out = StringBuffer();
  for (final ch in lower.split('')) {
    out.write(_diacritics[ch] ?? ch);
  }
  return out.toString();
}
