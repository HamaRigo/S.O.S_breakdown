import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

import 'onboarding_screen.dart';

final profileProvider = FutureProvider.autoDispose<ProviderProfile?>((ref) {
  // Reload when someone else logs in.
  ref.watch(sessionProvider);
  return ref.watch(apiProvider).providerProfile();
});

/// Sign-up, waiting for approval, or approved. The server decides which.
class ProviderGate extends ConsumerWidget {
  const ProviderGate({super.key, required this.user});

  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    void reload() => ref.invalidate(profileProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.providerAppTitle),
        actions: [
          IconButton(
            tooltip: l.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: AsyncView(
        value: ref.watch(profileProvider),
        onRetry: reload,
        builder: (profile) {
          if (profile == null) return OnboardingForm(name: user.name, onSaved: reload);
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    profile.verified ? l.approvedTitle : l.pendingTitle,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(profile.verified ? l.approvedBody : l.pendingBody),
                  const SizedBox(height: 16),
                  if (!profile.verified) FilledButton(onPressed: reload, child: Text(l.checkAgain)),
                  TextButton(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => Scaffold(
                            appBar: AppBar(title: Text(l.editDetails)),
                            body: OnboardingForm(
                              name: user.name,
                              profile: profile,
                              onSaved: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                      );
                      reload();
                    },
                    child: Text(l.editDetails),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
