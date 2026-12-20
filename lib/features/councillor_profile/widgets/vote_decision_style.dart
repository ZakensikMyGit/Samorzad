import 'package:material_ui/material_ui.dart';

import '../../../data/models/models.dart';

/// Kolor + ikona każdej decyzji – JEDNO źródło dla kart głosowań i statystyk,
/// żeby „Za” wszędzie wyglądało tak samo.
///
/// Dlaczego morski / żółty / magenta, a nie klasyczne zielony / czerwony?
/// Paletę sprawdziliśmy walidatorem pod kątem daltonizmu: w ciemnym motywie
/// zieleń i żółty są dla protanopów prawie nie do odróżnienia (ΔE 2.9),
/// a zielony obok czerwonego to klasyczna pułapka. Ten zestaw przechodzi
/// w obu motywach. Zawsze idzie też w parze z ikoną i podpisem – kolor
/// nigdy nie niesie znaczenia sam.
///
/// Kolejność [ordered] jest celowa: Za → Wstrzymał się → Przeciw → Nieobecny.
/// Żółty między morskim a magentą rozdziela dwa najważniejsze kolory
/// (a przy okazji to naturalna skala „od poparcia do sprzeciwu”).
class VoteDecisionStyle {
  const VoteDecisionStyle._({
    required this.light,
    required this.dark,
    required this.icon,
    required this.darkInk,
  });

  final Color light;
  final Color dark;
  final IconData icon;

  /// Czy tekst NA wypełnieniu ma być ciemny (żółty i jasny szary), czy biały.
  final bool darkInk;

  Color color(Brightness b) => b == Brightness.dark ? dark : light;

  /// Kolor tekstu wewnątrz segmentu wypełnionego tym kolorem.
  Color onColor(Brightness b) =>
      darkInk && !(b == Brightness.dark && this == _absent) ? const Color(0xFF0B0B0B) : Colors.white;

  static const _for = VoteDecisionStyle._(
    light: Color(0xFF00A888),
    dark: Color(0xFF00A888),
    icon: Icons.thumb_up_alt_outlined,
    darkInk: false,
  );
  static const _abstain = VoteDecisionStyle._(
    light: Color(0xFFF2A600),
    dark: Color(0xFFD28E05),
    icon: Icons.remove_circle_outline,
    darkInk: true,
  );
  static const _against = VoteDecisionStyle._(
    light: Color(0xFFE24D8B),
    dark: Color(0xFFE24D8B),
    icon: Icons.thumb_down_alt_outlined,
    darkInk: false,
  );
  // Nieobecność to „brak głosu”, nie kolejna seria – dlatego neutralna szarość.
  static const _absent = VoteDecisionStyle._(
    light: Color(0xFFA3A3A3),
    dark: Color(0xFF5E5E5E),
    icon: Icons.person_off_outlined,
    darkInk: true,
  );
  static const _unknown = VoteDecisionStyle._(
    light: Color(0xFFA3A3A3),
    dark: Color(0xFF5E5E5E),
    icon: Icons.help_outline,
    darkInk: true,
  );

  static VoteDecisionStyle of(VoteDecision d) => switch (d) {
        VoteDecision.forVote => _for,
        VoteDecision.abstain => _abstain,
        VoteDecision.against => _against,
        VoteDecision.absent => _absent,
        VoteDecision.unknown => _unknown,
      };

  /// Kolejność segmentów na pasku i pozycji w legendzie.
  static const ordered = [
    VoteDecision.forVote,
    VoteDecision.abstain,
    VoteDecision.against,
    VoteDecision.absent,
  ];
}
