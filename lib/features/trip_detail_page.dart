import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:tripflow_core/tripflow_core.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

class TripDetailPage extends ConsumerStatefulWidget {
  const TripDetailPage({super.key, required this.tripId});
  final String tripId;
  @override
  ConsumerState<TripDetailPage> createState() => _State();
}

class _State extends ConsumerState<TripDetailPage> {
  String? _departureId;
  int _seats = 1;
  bool _busy = false;
  // One key per booking intent so retries never double-book.
  String _intentKey = const Uuid().v4();

  Future<void> _book() async {
    setState(() => _busy = true);
    try {
      final r = await ref.read(bookingRepoProvider).startBooking(
          departureId: _departureId!, seats: _seats, idempotencyKey: _intentKey);
      await launchUrl(Uri.parse(r.checkoutUrl), mode: LaunchMode.externalApplication);
      _intentKey = const Uuid().v4();
      ref.invalidate(myBookingsProvider);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not reserve seats. They may no longer be available.')));
    } finally {
      if (mounted) setState(() => _busy = false);
      ref.invalidate(departuresProvider(widget.tripId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripProvider(widget.tripId));
    final deps = ref.watch(departuresProvider(widget.tripId));
    final itin = ref.watch(itineraryProvider(widget.tripId));
    return Scaffold(
      appBar: AppBar(title: Text(trip.valueOrNull?.title ?? 'Trip')),
      body: trip.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (t) => ListView(padding: const EdgeInsets.all(16), children: [
          Text(t.destination, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(t.description),
          const Divider(height: 32),
          Text('Itinerary', style: Theme.of(context).textTheme.titleLarge),
          ...itin.maybeWhen(
              data: (days) => days.map((d) => ListTile(
                  leading: CircleAvatar(child: Text('${d['day_number']}')),
                  title: Text(d['title']), subtitle: Text(d['details'] ?? ''))),
              orElse: () => const []),
          const Divider(height: 32),
          Text('Departures', style: Theme.of(context).textTheme.titleLarge),
          ...deps.maybeWhen(
              data: (list) => list.map((d) => RadioListTile<String>(
                    value: d.id, groupValue: _departureId,
                    onChanged: d.seatsAvailable > 0 ? (v) => setState(() => _departureId = v) : null,
                    title: Text(DateFormat.yMMMd().format(d.startsOn)),
                    subtitle: Text('${formatMoney(d.priceCents, d.currency)} per seat • '
                        '${d.seatsAvailable > 0 ? '${d.seatsAvailable} seats left' : 'Sold out'}'),
                  )),
              orElse: () => const []),
          Row(children: [
            const Text('Seats'),
            IconButton(onPressed: _seats > 1 ? () => setState(() => _seats--) : null, icon: const Icon(Icons.remove)),
            Text('$_seats'),
            IconButton(onPressed: _seats < 10 ? () => setState(() => _seats++) : null, icon: const Icon(Icons.add)),
          ]),
          FilledButton(onPressed: _departureId == null || _busy ? null : _book,
              child: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                           : const Text('Reserve & pay')),
          const Padding(padding: EdgeInsets.only(top: 8),
              child: Text('Seats are held for 15 minutes. Your booking is confirmed once payment is verified.')),
        ]),
      ),
    );
  }
}
