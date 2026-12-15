import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

import 'onboarding_screen.dart';
import 'work_screen.dart';

final profileProvider = FutureProvider.autoDispose<ProviderProfile?>((ref) {
  // Reload when someone else logs in.
  ref.watch(sessionProvider);
  return ref.watch(apiProvider).providerProfile();
});

/// Sign-up, waiting for approval, or approved. The server decides which.
class ProviderGate extends ConsumerWidget {
  const ProviderGate({super.key, required this.user});

  final User user;

  Future<void> _edit(BuildContext context, ProviderProfile profile, VoidCallback reload) async {
    final l = AppLocalizations.of(context);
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
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    // Stop offers first. During a job this is refused, and logging out still works.
    try {
      await ref.read(apiProvider).goOffline();
    } on ApiException catch (e) {
      debugPrint('Could not go offline: $e');
    }
    await ref.read(sessionProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    void reload() => ref.invalidate(profileProvider);
    final approved = ref.watch(profileProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(l.providerAppTitle)),
        actions: [
          const SosPill(),
          if (approved != null && approved.verified)
            IconButton(
              tooltip: l.editDetails,
              icon: const Icon(Icons.edit),
              onPressed: () => _edit(context, approved, reload),
            ),
          IconButton(
            tooltip: l.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => _signOut(context, ref),
          ),
        ],
      ),
      body: AsyncView(
        value: ref.watch(profileProvider),
        onRetry: reload,
        builder: (profile) {
          if (profile == null) return OnboardingForm(name: user.name, onSaved: reload);
          if (profile.verified) return const WorkScreen();
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.pendingTitle, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(l.pendingBody),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: reload, child: Text(l.checkAgain)),
                  TextButton(
                    onPressed: () => _edit(context, profile, reload),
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
