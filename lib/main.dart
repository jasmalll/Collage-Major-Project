import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'router.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _anon = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: _url, anonKey: _anon); // anon key only; never a service-role key
  runApp(const ProviderScope(child: TripFlowApp()));
}

class TripFlowApp extends ConsumerWidget {
  const TripFlowApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'TripFlow',
        routerConfig: ref.watch(routerProvider),
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF0E7C86)),
        darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark, colorSchemeSeed: const Color(0xFF0E7C86)),
      );
}
