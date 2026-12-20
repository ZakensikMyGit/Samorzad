import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/open_url.dart';
import '../../../data/models/models.dart';

/// Rozwijany panel „Szczegóły”: biogram, komisje, kontakt, oświadczenia.
/// Domyślnie zwinięty – najważniejsza na profilu jest historia głosowań.
class DetailsPanel extends StatelessWidget {
  const DetailsPanel({super.key, required this.details});

  final CouncillorDetails details;

  @override
  Widget build(BuildContext context) {
    final person = details.summary.person;
    final hasContact = person.email != null || person.phone != null;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      // clipBehavior – efekt „rozlania” po kliknięciu nie wychodzi poza
      // zaokrąglone rogi karty.
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.info_outline),
        title: const Text('Szczegóły'),
        // Bez tych dwóch linii ExpansionTile rysuje własne linie podziału,
        // które w karcie wyglądają jak błąd.
        shape: const Border(),
        collapsedShape: const Border(),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (person.bio != null) ...[
            const _SectionTitle('Biogram'),
            Text(person.bio!),
          ],
          const _SectionTitle('Komisje'),
          if (details.committees.isEmpty)
            const Text('Brak danych o komisjach.')
          else
            // Rekord (Committee, String role) rozpakowujemy wzorcem w pętli.
            for (final (committee, role) in details.committees)
              _Bullet('${committee.name} – ${committeeRoleLabel(role)}'),
          if (hasContact) ...[
            const _SectionTitle('Kontakt'),
            if (person.email != null)
              _LinkRow(
                icon: Icons.email_outlined,
                label: person.email!,
                url: 'mailto:${person.email}',
              ),
            if (person.phone != null)
              _LinkRow(
                icon: Icons.phone_outlined,
                label: person.phone!,
                // tel: nie lubi spacji – "+48 600 000 000" → "+48600000000".
                url: 'tel:${person.phone!.replaceAll(' ', '')}',
              ),
          ],
          const _SectionTitle('Oświadczenia majątkowe'),
          if (details.declarations.isEmpty)
            const Text('Brak opublikowanych oświadczeń.')
          else
            for (final d in details.declarations)
              _LinkRow(
                icon: Icons.picture_as_pdf_outlined,
                label: '${d.year} – ${declarationKindLabel(d.kind)}',
                url: d.url,
              ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  '),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// Klikalny wiersz z ikoną – otwiera link poza aplikacją.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.icon, required this.label, required this.url});

  final IconData icon;
  final String label;
  final String url;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: () => openExternalUrl(context, url),
      child: Padding(
        // Min. ~48 px wysokości razem z tekstem – wygodny cel dla palca.
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: TextStyle(color: color))),
            Icon(Icons.open_in_new, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}
