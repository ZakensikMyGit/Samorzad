import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/councillor_avatar.dart';
import '../../../data/models/models.dart';

/// Stały nagłówek profilu: awatar, imię i nazwisko, klub, od kiedy mandat.
/// Dostaje gotowy [CouncillorSummary] – nie zna providerów, więc łatwo go
/// przetestować i użyć gdzie indziej (np. w porównywarce radnych).
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.summary});

  final CouncillorSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final person = summary.person;
    final mandate = summary.mandate;
    final party = summary.party;
    final partyColor = colorFromHex(party?.colorHex);
    final roleLabel = mandateRoleLabel(mandate.role);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          CouncillorAvatar(person: person, color: partyColor, radius: 36),
          const SizedBox(width: 16),
          // Expanded – długie nazwisko lub nazwa klubu zawija się zamiast
          // wychodzić poza ekran (żółto-czarny pasek overflow).
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(person.fullName, style: theme.textTheme.titleLarge),
                if (roleLabel != null)
                  Text(roleLabel, style: theme.textTheme.bodyMedium),
                if (party != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.circle, size: 10, color: partyColor),
                      const SizedBox(width: 6),
                      Expanded(child: Text(party.name, style: theme.textTheme.bodyMedium)),
                    ],
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'Mandat od ${formatDate(mandate.startDate)}'
                  '${mandate.electoralDistrict == null ? '' : ' · ${mandate.electoralDistrict}'}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
