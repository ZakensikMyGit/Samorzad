import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/vote_decision_style.dart';
import '../councillor_profile_providers.dart';

/// Wyszukiwarka i filtry nad listą głosowań.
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

  @override
  Widget build(BuildContext context) {
    final provider = voteHistoryFilterProvider(widget.mandateId);
    final filter = ref.watch(provider);
    final notifier = ref.read(provider.notifier);

    // „Wyczyść filtry” (przycisk pod pustą listą) zmienia stan z zewnątrz –
    // pole tekstowe musi to odzwierciedlić.
    ref.listen(provider.select((f) => f.query), (_, query) {
      if (_controller.text != query) _controller.text = query;
    });

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                    : IconButton(
                        tooltip: 'Wyczyść wyszukiwanie',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          notifier.setQuery('');
                        },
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
