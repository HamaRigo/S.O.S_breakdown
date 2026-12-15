import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

import 'src/provider_gate.dart';

void main() => runApp(const ProviderScope(retry: noRetry, child: DriverApp()));

class DriverApp extends StatelessWidget {
  const DriverApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BreakdownApp(
      title: (l) => l.providerAppTitle,
      home: AuthGate(home: (user) => ProviderGate(user: user)),
    );
  }
}
