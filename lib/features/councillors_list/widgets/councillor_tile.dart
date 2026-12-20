import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/councillor_avatar.dart';
import '../../../data/models/models.dart';
import '../../councillor_profile/councillor_profile_screen.dart';

/// Jeden wiersz listy: zdjęcie/inicjały, imię i nazwisko, klub, od kiedy w radzie.
class CouncillorTile extends StatelessWidget {
  const CouncillorTile({super.key, required this.councillor});

  final CouncillorSummary councillor;

  @override
  Widget build(BuildContext context) {
    final person = councillor.person;
    final mandate = councillor.mandate;
    final party = councillor.party;

    final subtitleParts = [
      'od ${formatDate(mandate.startDate)}',
      if (mandate.electoralDistrict != null) mandate.electoralDistrict!,
    ];

    return ListTile(
      leading: CouncillorAvatar(person: person, color: colorFromHex(party?.colorHex)),
      title: Text(person.fullName),
      subtitle: Text(subtitleParts.join(' · ')),
      trailing: party == null ? null : _PartyChip(party: party),
      onTap: () => context.push(CouncillorProfileScreen.location(mandate.id)),
    );
  }
}

class _PartyChip extends StatelessWidget {
  const _PartyChip({required this.party});

  final Party party;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(party.colorHex) ?? Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: party.name,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          party.shortName ?? party.name,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
