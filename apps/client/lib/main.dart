import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

import 'src/home_screen.dart';

void main() => runApp(const ProviderScope(retry: noRetry, child: ClientApp()));

class ClientApp extends StatelessWidget {
  const ClientApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BreakdownApp(
      title: (l) => l.clientAppTitle,
      home: AuthGate(home: (user) => const HomeScreen()),
    );
  }
}
