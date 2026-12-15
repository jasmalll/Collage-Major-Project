import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tripflow_core/tripflow_core.dart';

class BookingsPage extends ConsumerWidget {
  const BookingsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(myBookingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My bookings')),
      body: bookings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? const Center(child: Text('No bookings yet'))
            : ListView(children: [
                for (final b in list)
                  ListTile(
                    title: Text('${b.reference} • ${b.status.replaceAll('_', ' ')}'),
                    subtitle: Text('${b.seats} seat(s) • ${formatMoney(b.totalCents, b.currency)}'),
                    trailing: b.status == 'confirmed'
                        ? TextButton(
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text('Cancel booking?'),
                                  content: const Text('Refunds follow the company cancellation policy.'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
                                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cancel booking')),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await ref.read(bookingRepoProvider).cancel(b.id);
                                ref.invalidate(myBookingsProvider);
                              }
                            },
                            child: const Text('Cancel'))
                        : null,
                  ),
              ]),
      ),
    );
  }
}
