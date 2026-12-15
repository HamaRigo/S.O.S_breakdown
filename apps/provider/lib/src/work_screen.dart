import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

import 'active_job_view.dart';
import 'offer_view.dart';

/// For an approved provider: go online, receive offers, work the job.
///
/// Works only while the app is open. Background tracking and push arrive in M3 and M5.
class WorkScreen extends ConsumerStatefulWidget {
  const WorkScreen({super.key});

  @override
  ConsumerState<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends ConsumerState<WorkScreen> {
  static const _heartbeat = Duration(seconds: 20);

  bool _online = false;
  Job? _job;
  Position2? _at;
  DateTime? _sent;

  Future<void> _refresh() async {
    final api = ref.read(apiProvider);
    final state = await api.providerState();
    final job = state.jobId == null ? null : await api.job(state.jobId!);
    if (!mounted) return;
    setState(() {
      _online = state.online;
      _job = job;
    });
    if (state.online || job != null) await _report();
  }

  /// The heartbeat that keeps this provider eligible (AGENTS.md §9).
  Future<void> _report({bool now = false}) async {
    if (!now && _sent != null && DateTime.now().difference(_sent!) < _heartbeat) return;
    final at = await ref.read(locationProvider)();
    await ref.read(apiProvider).sendLocation(at.lat, at.lng);
    _sent = DateTime.now();
    if (mounted) setState(() => _at = at);
  }

  Future<void> _setOnline(bool online) async {
    await tryAction(context, () async {
      final api = ref.read(apiProvider);
      if (online) {
        final at = await ref.read(locationProvider)();
        await api.goOnline(at.lat, at.lng);
        _at = at;
        _sent = DateTime.now();
      } else {
        await api.goOffline();
      }
      await _refresh();
    });
  }

  Future<void> _act(JobAction action, {int? finalPrice}) async {
    final job = _job!;
    await tryAction(context, () async {
      // The server checks the arrival distance against the latest position it has.
      if (action == JobAction.arrived) await _report(now: true);
      await ref.read(apiProvider).act(job.id, action, finalPrice: finalPrice);
    });
    if (!mounted) return;
    await tryAction(context, _refresh);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final job = _job;
    final Widget body;
    if (job == null) {
      body = MapAndSheet(
        icon: Icons.local_shipping,
        children: [
          Text(
            _online ? l.waitingForJobs : l.offline,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(l.keepOpen),
          const SizedBox(height: 16),
          if (_online)
            OutlinedButton(onPressed: () => _setOnline(false), child: Text(l.goOffline))
          else
            BusyButton(label: l.goOnline, onPressed: () => _setOnline(true)),
        ],
      );
    } else if (job.status == JobStatus.offered) {
      body = OfferView(key: ValueKey(job.id), job: job, from: _at, onAction: _act);
    } else {
      body = ActiveJobView(job: job, onAction: _act);
    }

    return Poller(
      interval: const Duration(seconds: 3),
      onTick: _refresh,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Chip(
                  avatar: Icon(
                    _online ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: 18,
                  ),
                  label: Text(_online ? l.online : l.offline),
                ),
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
