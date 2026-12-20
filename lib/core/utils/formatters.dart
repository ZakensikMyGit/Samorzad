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
