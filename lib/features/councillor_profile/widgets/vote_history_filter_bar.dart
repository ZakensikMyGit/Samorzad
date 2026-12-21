import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/vote_decision_style.dart';
import '../../topics/topic_edit_dialog.dart';
import '../../topics/topics_providers.dart';
import '../../topics/topics_screen.dart';
import '../councillor_profile_providers.dart';

/// Ulubione tematy, wyszukiwarka i filtry nad listą głosowań.
///
/// ConsumerStatefulWidget, bo TextEditingController to zasób z cyklem życia
/// (trzeba go zwolnić w dispose). Sam TEKST filtra trzymamy jednak
/// w providerze – kontroler jest tylko „okienkiem” do edycji.
class VoteHistoryFilterBar extends ConsumerStatefulWidget {
  const VoteHistoryFilterBar({super.key, required this.mandateId});

  final String mandateId;

  @override
  ConsumerState<VoteHistoryFilterBar> createState() => _VoteHistoryFilterBarState();
}

class _VoteHistoryFilterBarState extends ConsumerState<VoteHistoryFilterBar> {
  // Startowy tekst z providera: po powrocie na zakładkę pole nie jest puste,
  // jeśli filtr nadal działa.
  late final _controller = TextEditingController(
    text: ref.read(voteHistoryFilterProvider(widget.mandateId)).query,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Gwiazdka w wyszukiwarce: wpisane hasło -> nowy temat, od razu wybrany.
  Future<void> _saveQueryAsTopic() async {
    final query = _controller.text.trim();
    final draft = await showTopicEditDialog(
      context,
      title: 'Zapisz jako temat',
      initialName: query.isEmpty ? '' : query[0].toUpperCase() + query.substring(1),
      initialKeywords: query.split(RegExp(r'\s+')),
    );
    if (draft == null) return;
    final topic = await ref.read(topicsProvider.notifier).add(name: draft.name, keywords: draft.keywords);
    // Temat zastępuje wpisane hasło – inaczej filtrowałyby oba naraz.
    final filter = ref.read(voteHistoryFilterProvider(widget.mandateId).notifier);
    filter.setQuery('');
    filter.toggleTopic(topic.id);
  }

  @override
  Widget build(BuildContext context) {
    final provider = voteHistoryFilterProvider(widget.mandateId);
    final allTopics = ref.watch(topicsProvider).value ?? const [];
    final filter = ref.watch(provider);
    final notifier = ref.read(provider.notifier);

    // „Wyczyść filtry” (przycisk pod pustą listą) zmienia stan z zewnątrz –
    // pole tekstowe musi to odzwierciedlić.
    ref.listen(provider.select((f) => f.query), (_, query) {
      if (_controller.text != query) _controller.text = query;
    });

    // Wybrany temat usunięto na ekranie „Moje tematy” (profil jest pod nim
    // na stosie, więc ten widget wciąż żyje) – zdejmujemy go z filtra.
    ref.listen(topicsProvider, (_, next) {
      final selected = ref.read(provider).topicId;
      final all = next.value;
      if (selected != null && all != null && !all.any((t) => t.id == selected)) {
        notifier.toggleTopic(selected);
      }
    });

    // Wybrany temat zawsze na początku rzędu: inaczej mógłby siedzieć za
    // krawędzią ekranu i nie byłoby widać, co właściwie filtruje listę.
    final topics = [
      ...allTopics.where((t) => t.id == filter.topicId),
      ...allTopics.where((t) => t.id != filter.topicId),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tematy w jednym przewijanym wierszu – może ich być kilkanaście,
          // a nie chcemy, żeby zepchnęły listę głosowań w dół ekranu.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // Na POCZĄTKU rzędu: przy kilku tematach koniec rzędu chowa się
                // za krawędzią ekranu i nikt by tego chipa nie znalazł.
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: const Icon(Icons.bookmarks_outlined, size: 18),
                    label: const Text('Moje tematy'),
                    // push<String> czeka na wynik: id tematu klikniętego na liście
                    // albo null, gdy użytkownik wrócił strzałką.
                    onPressed: () async {
                      final id = await context.push<String>(TopicsScreen.pickLocation);
                      if (id != null) notifier.selectTopic(id);
                    },
                  ),
                ),
                for (final topic in topics)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      avatar: filter.topicId == topic.id ? null : const Icon(Icons.bookmark_outline, size: 18),
                      label: Text(topic.name),
                      selected: filter.topicId == topic.id,
                      onSelected: (_) => notifier.toggleTopic(topic.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            onChanged: notifier.setQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Szukaj w tytułach, np. parking',
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              isDense: true,
              // ListenableBuilder: ikona „×” pojawia się od pierwszej litery,
              // bez przebudowy całego paska.
              suffixIcon: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => _controller.text.isEmpty
                    ? const SizedBox.shrink()
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Zapisz jako temat',
                            icon: const Icon(Icons.bookmark_add_outlined),
                            onPressed: _saveQueryAsTopic,
                          ),
                          IconButton(
                            tooltip: 'Wyczyść wyszukiwanie',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _controller.clear();
                              notifier.setQuery('');
                            },
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Wrap: na wąskim ekranie chipy przejdą do drugiej linii.
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final d in VoteDecisionStyle.ordered)
                FilterChip(
                  label: Text(d.label),
                  selected: filter.decisions.contains(d),
                  onSelected: (_) => notifier.toggleDecision(d),
                ),
              FilterChip(
                avatar: filter.resolutionsOnly ? null : const Icon(Icons.gavel, size: 18),
                label: const Text('Tylko uchwały'),
                selected: filter.resolutionsOnly,
                onSelected: notifier.setResolutionsOnly,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
