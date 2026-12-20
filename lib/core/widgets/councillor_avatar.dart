import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';

/// Zdjęcie radnego albo – gdy go nie ma / jeszcze się ładuje – inicjały
/// w kolorze klubu. Używane na liście i w nagłówku profilu (różny [radius]).
class CouncillorAvatar extends StatelessWidget {
  const CouncillorAvatar({super.key, required this.person, this.color, this.radius});

  final Person person;
  final Color? color;

  /// null = domyślny rozmiar CircleAvatar (20).
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final initials = '${person.firstName[0]}${person.lastName[0]}';
    final photo = person.photoUrl;
    return CircleAvatar(
      radius: radius,
      backgroundColor: color?.withValues(alpha: 0.15),
      foregroundImage: photo == null ? null : NetworkImage(photo),
      // Inicjały widać, dopóki zdjęcie się nie wczyta (albo gdy go nie ma).
      child: Text(
        initials,
        style: TextStyle(
          color: color,
          // Czcionka rośnie razem z awatarem.
          fontSize: radius == null ? null : radius! * 0.7,
        ),
      ),
    );
  }
}
