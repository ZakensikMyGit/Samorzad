import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../councillor_profile_providers.dart';

/// Filtr zakresu dat dla CAŁEGO profilu – steruje statystykami i historią.
/// Stoi nad obiema sekcjami, żeby było jasne, że dotyczy obu.
class DateRangeFilter extends ConsumerWidget {
  const DateRangeFilter({super.key, required this.mandateId, required this.mandateStart});

  final String mandateId;

  /// Najwcześniejsza data do wyboru w kalendarzu.
  final DateTime mandateStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(effectiveVoteDateRangeProvider(mandateId)).value;
    final isCustomRange = ref.watch(voteDateRangeProvider(mandateId)) != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: range == null ? null : () => _pickRange(context, ref, range),
              icon: const Icon(Icons.date_range),
              label: Text(
                range == null
                    ? 'Wczytywanie…'
                    : '${formatDate(range.start)} – ${formatDate(range.end)}',
              ),
            ),
          ),
          if (isCustomRange)
            IconButton(
              tooltip: 'Przywróć cały mandat',
              onPressed: () => ref.read(voteDateRangeProvider(mandateId).notifier).reset(),
              icon: const Icon(Icons.restart_alt),
            ),
        ],
      ),
    );
  }

  Future<void> _pickRange(BuildContext context, WidgetRef ref, DateTimeRange current) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: mandateStart,
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: current,
      helpText: 'Zakres głosowań',
      saveText: 'Zastosuj',
    );
    // null = użytkownik anulował. Po await używamy tylko ref, nie context.
    if (picked != null) {
      ref.read(voteDateRangeProvider(mandateId).notifier).setRange(picked);
    }
  }
}
