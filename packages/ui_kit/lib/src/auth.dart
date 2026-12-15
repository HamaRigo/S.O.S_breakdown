import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'login_screen.dart';
import 'session.dart';
import 'widgets.dart';

/// Shows the login screen until someone is logged in.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key, required this.home});

  final Widget Function(User user) home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Close any open screens when the user is logged out.
    ref.listen(sessionProvider, (previous, next) {
      if (previous?.value != null && next.value == null) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
    final session = ref.watch(sessionProvider);
    return session.when(
      data: (user) => user == null ? const LoginScreen() : home(user),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => Scaffold(
        body: AsyncView(
          value: session,
          onRetry: () => ref.invalidate(sessionProvider),
          builder: (_) => const SizedBox(),
        ),
      ),
    );
  }
}
