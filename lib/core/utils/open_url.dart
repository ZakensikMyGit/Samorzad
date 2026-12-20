import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Otwiera adres poza aplikacją: https → przeglądarka, mailto: → poczta,
/// tel: → telefon. Gdy się nie uda, pokazuje SnackBar zamiast rzucać wyjątkiem.
Future<void> openExternalUrl(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  // externalApplication = prawdziwa przeglądarka (PDF-y, zakładki, udostępnianie),
  // a nie okno WebView wewnątrz naszej aplikacji.
  final ok = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);

  // Po `await` ekran mógł już zostać zamknięty – wtedy context jest nieważny.
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Nie udało się otworzyć: $url')),
    );
  }
}
