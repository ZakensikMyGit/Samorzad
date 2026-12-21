import 'package:material_ui/material_ui.dart';

/// Wynik okna: nazwa i słowa kluczowe. null = użytkownik anulował.
typedef TopicDraft = ({String name, List<String> keywords});

/// Okno dodawania/edycji tematu. Zwraca dane, a NIE zapisuje ich samo –
/// o zapisie decyduje wywołujący (dodanie albo edycja), więc to samo okno
/// służy w obu przypadkach.
Future<TopicDraft?> showTopicEditDialog(
  BuildContext context, {
  String title = 'Nowy temat',
  String initialName = '',
  List<String> initialKeywords = const [],
}) {
  return showDialog<TopicDraft>(
    context: context,
    builder: (_) => _TopicEditDialog(
      title: title,
      initialName: initialName,
      initialKeywords: initialKeywords,
    ),
  );
}

/// „szkoł, przedszkol ,, nauczyc” -> [szkoł, przedszkol, nauczyc]
List<String> parseKeywords(String text) =>
    text.split(',').map((k) => k.trim()).where((k) => k.isNotEmpty).toList();

class _TopicEditDialog extends StatefulWidget {
  const _TopicEditDialog({required this.title, required this.initialName, required this.initialKeywords});

  final String title;
  final String initialName;
  final List<String> initialKeywords;

  @override
  State<_TopicEditDialog> createState() => _TopicEditDialogState();
}

class _TopicEditDialogState extends State<_TopicEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  late final _keywords = TextEditingController(text: widget.initialKeywords.join(', '));

  @override
  void dispose() {
    _name.dispose();
    _keywords.dispose();
    super.dispose();
  }

  void _submit() {
    // Form + validator: komunikat błędu pod polem, zamiast cichego „nic się nie dzieje”.
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop<TopicDraft>(
      (name: _name.text.trim(), keywords: parseKeywords(_keywords.text)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              autofocus: widget.initialName.isEmpty,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nazwa', hintText: 'np. Oświata'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Podaj nazwę tematu' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _keywords,
              decoration: const InputDecoration(
                labelText: 'Słowa kluczowe',
                hintText: 'szkoł, przedszkol, nauczyc',
                helperText: 'Oddziel przecinkami. Wystarczy początek słowa:\n'
                    '„szkoł” znajdzie „szkoła” i „szkół”.',
                helperMaxLines: 3,
              ),
              validator: (v) => parseKeywords(v ?? '').isEmpty ? 'Podaj co najmniej jedno słowo' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Anuluj')),
        FilledButton(onPressed: _submit, child: const Text('Zapisz')),
      ],
    );
  }
}
