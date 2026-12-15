import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tripflow_core/tripflow_core.dart';

class TripsPage extends ConsumerStatefulWidget {
  const TripsPage({super.key});
  @override
  ConsumerState<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends ConsumerState<TripsPage> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripSearchProvider(_query));
    return Scaffold(
      appBar: AppBar(title: const Text('Discover trips'), actions: [
        IconButton(tooltip: 'My bookings', icon: const Icon(Icons.confirmation_number_outlined),
            onPressed: () => context.go('/bookings')),
        IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout),
            onPressed: () => ref.read(supabaseProvider).auth.signOut()),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SearchBar(hintText: 'Search destinations or trips', leading: const Icon(Icons.search),
              onSubmitted: (v) => setState(() => _query = v)),
        ),
        Expanded(
          child: trips.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Could not load trips.\n$e', textAlign: TextAlign.center)),
            data: (list) => list.isEmpty
                ? const Center(child: Text('No trips found'))
                : RefreshIndicator(
                    onRefresh: () async => ref.refresh(tripSearchProvider(_query).future),
                    child: ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) => Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: ListTile(
                          title: Text(list[i].title),
                          subtitle: Text('${list[i].destination} • ${list[i].durationDays} days'),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.star, size: 16), Text(list[i].ratingAvg.toStringAsFixed(1))]),
                          onTap: () => context.go('/trip/${list[i].id}'),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ]),
    );
  }
}
