import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/error_view.dart';
import 'topic.dart';
import 'topic_edit_dialog.dart';
import 'topics_providers.dart';

/// „Moje tematy”: lista ulubionych tematów z dodawaniem, edycją i usuwaniem.
///
/// Dwa tryby:
///  • wybór ([pickMode], otwarte z profilu radnego) – kliknięcie tematu wraca
///    do profilu i zwraca id tematu, a profil włącza go w filtrze,
///  • zarządzanie (otwarte z listy radnych) – nie ma radnego, którego
///    głosowania można by filtrować, więc kliknięcie otwiera edycję.
///
/// Ekran NIE zna providerów profilu – tylko zwraca wynik (`context.pop(id)`).
/// O tym, co z nim zrobić, decyduje ten, kto go otworzył.
class TopicsScreen extends ConsumerWidget {
  const TopicsScreen({super.key, this.pickMode = false});

  final bool pickMode;

  static const routePath = '/tematy';

  /// Adres w trybie wyboru – parametr w URL, żeby trasa dało się odtworzyć.
  static const pickLocation = '$routePath?wybor=1';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topics = ref.watch(topicsProvider);
    final notifier = ref.read(topicsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(pickMode ? 'Wybierz temat' : 'Moje tematy')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final draft = await showTopicEditDialog(context);
          if (draft != null) await notifier.add(name: draft.name, keywords: draft.keywords);
        },
        icon: const Icon(Icons.add),
        label: const Text('Dodaj temat'),
      ),
      body: switch (topics) {
        AsyncValue(:final value?) when value.isEmpty => const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Nie masz jeszcze tematów.\nDodaj np. „Oświata”, żeby jednym '
                'kliknięciem filtrować głosowania radnych.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        AsyncValue(:final value?) => ListView(
            // Miejsce na FAB, żeby nie zasłaniał ostatniego tematu.
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  pickMode
                      ? 'Kliknij temat, żeby pokazać pasujące głosowania radnego. '
                          'Temat pasuje, gdy tytuł zawiera którekolwiek z jego słów.'
                      : 'Temat pasuje do głosowania, gdy tytuł zawiera którekolwiek '
                          'z jego słów. Tematy wybierasz w profilu radnego – '
                          'nad wyszukiwarką w zakładce „Głosowania”.',
                ),
              ),
              for (final (i, topic) in value.indexed)
                _TopicTile(topic: topic, index: i, pickMode: pickMode),
            ],
          ),
        AsyncValue(:final error?) => ErrorView(
            message: 'Nie udało się wczytać tematów.\n$error',
            onRetry: () => ref.invalidate(topicsProvider),
          ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _TopicTile extends ConsumerWidget {
  const _TopicTile({required this.topic, required this.index, required this.pickMode});

  final Topic topic;

  /// Pozycja na liście – żeby „Cofnij” przywróciło temat w to samo miejsce.
  final int index;

  final bool pickMode;

  Future<void> _edit(BuildContext context, TopicsNotifier notifier) async {
    final draft = await showTopicEditDialog(
      context,
      title: 'Edytuj temat',
      initialName: topic.name,
      initialKeywords: topic.keywords,
    );
    if (draft != null) await notifier.edit(topic.copyWith(name: draft.name, keywords: draft.keywords));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(topicsProvider.notifier);
    return ListTile(
      leading: const Icon(Icons.bookmark_outline),
      title: Text(topic.name),
      subtitle: Text(topic.keywords.join(', ')),
      // Kliknięcie w temat = „pokaż mi to”. Edycja ma własną ikonę ołówka,
      // żeby nikt nie trafił do niej przypadkiem.
      onTap: pickMode ? () => context.pop(topic.id) : () => _edit(context, notifier),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Edytuj temat „${topic.name}”',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(context, notifier),
          ),
          IconButton(
            tooltip: 'Usuń temat „${topic.name}”',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              // Messenger pobieramy PRZED usunięciem: po nim ten kafelek znika
              // z drzewa, a jego context przestaje być ważny (mounted == false).
              final messenger = ScaffoldMessenger.of(context);
              await notifier.remove(topic.id);
              // Cofnij zamiast okna „Czy na pewno?” – szybciej i tak samo bezpiecznie.
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Usunięto „${topic.name}”'),
                  action: SnackBarAction(
                    label: 'Cofnij',
                    onPressed: () => notifier.restore(topic, index),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
