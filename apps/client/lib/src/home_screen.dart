import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

import 'cars_screen.dart';
import 'contacts_screen.dart';
import 'history_screen.dart';
import 'job_view.dart';
import 'request_view.dart';

/// The job being shown, or null for the request screen.
final activeJobProvider = FutureProvider.autoDispose<String?>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(apiProvider).currentJobId();
});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Kept after the job ends, so the client sees how it ended.
  String? _jobId;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    final current = ref.watch(activeJobProvider);
    final jobId = _jobId ?? current.value;

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(l.clientAppTitle)),
        actions: [
          const SosPill(),
          PopupMenuButton<VoidCallback>(
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem(value: () => open(const HistoryScreen()), child: Text(l.history)),
              PopupMenuItem(value: () => open(const CarsScreen()), child: Text(l.myCars)),
              PopupMenuItem(
                value: () => open(const ContactsScreen()),
                child: Text(l.emergencyContacts),
              ),
              PopupMenuItem(
                value: () => ref.read(sessionProvider.notifier).signOut(),
                child: Text(l.signOut),
              ),
            ],
          ),
        ],
      ),
      body: jobId != null
          ? JobView(
              key: ValueKey(jobId),
              jobId: jobId,
              onClosed: () {
                setState(() => _jobId = null);
                ref.invalidate(activeJobProvider);
              },
              onLoaded: () => _jobId = jobId,
            )
          : AsyncView(
              value: current,
              onRetry: () => ref.invalidate(activeJobProvider),
              builder: (_) => RequestView(onRequested: (id) => setState(() => _jobId = id)),
            ),
    );
  }
}
