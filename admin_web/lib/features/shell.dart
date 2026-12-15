import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tripflow_core/tripflow_core.dart';
import '../providers.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});
  @override
  ConsumerState<AdminShell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<AdminShell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) {
    final role = ref.watch(roleProvider);
    return role.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
      data: (r) {
        if (r != 'admin' && r != 'staff') {
          return Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Your account does not have admin access.'),
            TextButton(onPressed: () => ref.read(supabaseProvider).auth.signOut(), child: const Text('Sign out')),
          ])));
        }
        final isAdmin = r == 'admin';
        final pages = <(String, IconData, Widget)>[
          if (isAdmin) ('Dashboard', Icons.insights, const _Dashboard()),
          ('Trips', Icons.map, const _TripsTable()),
          ('Bookings', Icons.confirmation_number, const _BookingsTable()),
          if (isAdmin) ('Complaints', Icons.report, const _Complaints()),
          if (isAdmin) ('Audit log', Icons.security, const _Audit()),
        ];
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              extended: true, selectedIndex: _i, onDestinationSelected: (v) => setState(() => _i = v),
              destinations: [for (final p in pages) NavigationRailDestination(icon: Icon(p.$2), label: Text(p.$1))],
              trailing: Expanded(child: Align(alignment: Alignment.bottomCenter,
                child: IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout),
                    onPressed: () => ref.read(supabaseProvider).auth.signOut()))),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: pages[_i].$3),
          ]),
        );
      },
    );
  }
}

Widget _table(AsyncValue<List<Map<String, dynamic>>> v, List<String> cols) => v.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (rows) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: DataTable(
            columns: [for (final c in cols) DataColumn(label: Text(c))],
            rows: [for (final r in rows) DataRow(cells: [for (final c in cols) DataCell(Text('${r[c] ?? ''}'))])],
          ),
        ),
      ),
    );

class _Dashboard extends ConsumerWidget {
  const _Dashboard();
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(statsProvider).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (s) => Padding(padding: const EdgeInsets.all(24), child: Wrap(spacing: 16, runSpacing: 16, children: [
          _Stat('Confirmed bookings', '${s['confirmed']}'),
          _Stat('Cancelled', '${s['cancelled']}'),
          _Stat('Revenue', (s['revenue_cents']! / 100).toStringAsFixed(2)),
        ])),
      );
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Card(child: SizedBox(width: 220, height: 110,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(value, style: Theme.of(context).textTheme.headlineMedium), Text(label)])));
}

class _TripsTable extends ConsumerWidget {
  const _TripsTable();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _table(ref.watch(adminTripsProvider).whenData((v) => List<Map<String, dynamic>>.from(v)),
          ['title', 'destination', 'status', 'duration_days']);
}

class _BookingsTable extends ConsumerWidget {
  const _BookingsTable();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _table(ref.watch(adminBookingsProvider).whenData((v) => List<Map<String, dynamic>>.from(v)),
          ['reference', 'status', 'seats', 'total_cents', 'created_at']);
}

class _Complaints extends ConsumerWidget {
  const _Complaints();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _table(ref.watch(adminComplaintsProvider).whenData((v) => List<Map<String, dynamic>>.from(v)),
          ['subject', 'status', 'created_at']);
}

class _Audit extends ConsumerWidget {
  const _Audit();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _table(ref.watch(auditLogsProvider).whenData((v) => List<Map<String, dynamic>>.from(v)),
          ['created_at', 'actor_id', 'action', 'entity', 'entity_id']);
}
