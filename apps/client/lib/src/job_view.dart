import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

/// Live tracking, from searching to completed.
class JobView extends ConsumerStatefulWidget {
  const JobView({super.key, required this.jobId, required this.onClosed, required this.onLoaded});

  final String jobId;
  final VoidCallback onClosed;
  final VoidCallback onLoaded;

  @override
  ConsumerState<JobView> createState() => _JobViewState();
}

class _JobViewState extends ConsumerState<JobView> {
  Job? _job;

  Future<void> _refresh() async {
    final job = await ref.read(apiProvider).job(widget.jobId);
    widget.onLoaded();
    if (mounted) setState(() => _job = job);
  }

  Future<void> _cancel() async {
    final l = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.cancelConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.keepJob)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l.cancelJob)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await tryAction(context, () async {
      await ref.read(apiProvider).act(widget.jobId, JobAction.cancel);
      await _refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final job = _job;
    return Poller(
      interval: const Duration(seconds: 3),
      onTick: _refresh,
      child: job == null
          ? const Center(child: CircularProgressIndicator())
          : _content(context, job),
    );
  }

  Widget _content(BuildContext context, Job job) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final status = job.status;
    final over = const {
      JobStatus.completed,
      JobStatus.cancelledByClient,
      JobStatus.noProviderFound,
    }.contains(status);
    final searching = status == JobStatus.searching || status == JobStatus.offered;
    final title = switch (status) {
      JobStatus.searching || JobStatus.offered || JobStatus.cancelledByProvider => l.searchingTitle,
      JobStatus.onTheWay => l.onTheWayTitle,
      JobStatus.arrived => l.arrivedTitle,
      JobStatus.inService => l.inServiceTitle,
      JobStatus.inTransit => l.inTransitTitle,
      JobStatus.completed => l.completedTitle,
      JobStatus.cancelledByClient => l.cancelledTitle,
      JobStatus.noProviderFound => l.noProviderTitle,
    };
    final steps = switch (status) {
      JobStatus.onTheWay => 2,
      JobStatus.arrived || JobStatus.inService || JobStatus.inTransit || JobStatus.completed => 3,
      _ => 0,
    };
    final provider = job.other;
    final canCancel =
        nextStatus(JobAction.cancel, status, actor: JobActor.client, isTow: job.isTow) != null;

    return MapAndSheet(
      icon: searching || over ? Icons.directions_car : Icons.local_shipping,
      children: [
        Text(l.jobNumber(job.number), style: text.labelMedium),
        Text(title, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        if (searching) const LinearProgressIndicator(),
        if (status == JobStatus.noProviderFound) Text(l.noProviderBody),
        if (steps > 0)
          ProgressSteps(labels: [l.stepAccepted, l.stepOnTheWay, l.stepArrived], done: steps),
        if (status == JobStatus.completed && job.finalPrice != null) ...[
          const SizedBox(height: 12),
          Text(l.payCash(money(job.finalPrice!)), style: text.titleLarge),
        ],
        const SizedBox(height: 16),
        if (provider != null && !over) ...[
          KitCard(
            child: Row(
              children: [
                const CircleAvatar(child: Icon(Icons.person)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(provider.name ?? provider.phone, style: text.titleMedium),
                      if (provider.truckPlate != null) Text(provider.truckPlate!),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: l.call,
                  icon: const Icon(Icons.call),
                  onPressed: () =>
                      ref.read(launcherProvider)(Uri(scheme: 'tel', path: provider.phone)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(serviceName(l, job.service)),
          children: [
            for (final line in [job.vehicle, job.pickupNote, job.notes])
              if (line != null && line.isNotEmpty)
                Align(alignment: AlignmentDirectional.centerStart, child: Text(line)),
          ],
        ),
        if (over)
          FilledButton(onPressed: widget.onClosed, child: Text(l.done))
        else if (canCancel)
          OutlinedButton(onPressed: _cancel, child: Text(l.cancelJob)),
      ],
    );
  }
}
