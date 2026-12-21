import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/error_view.dart';
import '../topics/topics_screen.dart';
import 'councillors_list_provider.dart';
import 'widgets/councillor_tile.dart';

class CouncillorsListScreen extends ConsumerWidget {
  const CouncillorsListScreen({super.key});

  static const routePath = '/';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final councillors = ref.watch(councillorsListProvider);
    final jurisdiction = ref.watch(currentJurisdictionProvider);

    return Scaffold(
      appBar: AppBar(
        // .value jest null, dopóki miasto się ładuje – wtedy pokaż sam napis "Radni".
        title: Text(
          jurisdiction.value == null ? 'Radni' : 'Radni – ${jurisdiction.value!.name}',
        ),
        actions: [
          IconButton(
            tooltip: 'Moje tematy',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => context.push(TopicsScreen.routePath),
          ),
        ],
      ),
      // AsyncValue ma zawsze jeden z trzech stanów – .when wymusza obsługę każdego.
      body: councillors.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          message: 'Nie udało się wczytać listy radnych.\n$error',
          onRetry: () => ref.invalidate(councillorsListProvider),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('Brak radnych dla tego miasta.'));
          }
          return RefreshIndicator(
            // Pociągnięcie w dół = pobierz jeszcze raz.
            onRefresh: () => ref.refresh(councillorsListProvider.future),
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) => CouncillorTile(councillor: list[i]),
            ),
          );
        },
      ),
    );
  }
}
