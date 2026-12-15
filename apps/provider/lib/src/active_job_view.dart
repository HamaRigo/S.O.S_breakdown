import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

/// The direction window and job steps.
class ActiveJobView extends ConsumerWidget {
  const ActiveJobView({super.key, required this.job, required this.onAction});

  final Job job;
  final Future<void> Function(JobAction action, {int? finalPrice}) onAction;

  Future<void> _complete(BuildContext context) async {
    final price = await showDialog<int>(context: context, builder: (_) => const _PriceDialog());
    if (price != null) await onAction(JobAction.complete, finalPrice: price);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final client = job.other;
    // The one next step, from the same rules the server applies.
    final next = [
      JobAction.arrived,
      JobAction.start,
      JobAction.loaded,
      JobAction.complete,
    ].where((a) => nextStatus(a, job.status, actor: JobActor.provider, isTow: job.isTow) != null);
    final action = next.firstOrNull;
    final canCancel =
        nextStatus(JobAction.cancel, job.status, actor: JobActor.provider, isTow: job.isTow) !=
        null;

    return MapAndSheet(
      children: [
        Text(l.jobNumber(job.number), style: text.labelMedium),
        Text(switch (job.status) {
          JobStatus.onTheWay => l.statusNavigating,
          JobStatus.arrived => l.stepArrived,
          JobStatus.inService => l.inServiceTitle,
          JobStatus.inTransit => l.inTransitTitle,
          _ => serviceName(l, job.service),
        }, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        KitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(client?.name ?? client?.phone ?? '', style: text.titleMedium),
              if (job.vehicle != null) Text(job.vehicle!),
              Text(serviceName(l, job.service)),
              if (job.pickupNote != null) Text(job.pickupNote!),
              if (job.notes != null) Text(job.notes!),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (client != null)
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.call),
                        label: Text(l.call),
                        onPressed: () =>
                            ref.read(launcherProvider)(Uri(scheme: 'tel', path: client.phone)),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.navigation),
                      label: Text(l.navigate),
                      onPressed: () => ref.read(launcherProvider)(
                        Uri.https('www.google.com', '/maps/dir/', {
                          'api': '1',
                          'destination': '${job.lat},${job.lng}',
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (action != null)
          BusyButton(
            key: ValueKey(action),
            label: switch (action) {
              JobAction.arrived => l.markArrived,
              JobAction.start => l.startService,
              JobAction.loaded => l.vehicleLoaded,
              _ => l.completeJob,
            },
            onPressed: () => action == JobAction.complete ? _complete(context) : onAction(action),
          ),
        if (canCancel)
          TextButton(
            onPressed: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(l.cancelConfirm),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l.keepJob),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(l.cancelJob),
                    ),
                  ],
                ),
              );
              if (yes == true) await onAction(JobAction.cancel);
            },
            child: Text(l.cancelJob),
          ),
      ],
    );
  }
}

/// Returns the cash collected, in the smallest currency unit.
class _PriceDialog extends StatefulWidget {
  const _PriceDialog();

  @override
  State<_PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends State<_PriceDialog> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.completeJob),
      content: TextField(
        key: const Key('amount'),
        controller: _amount,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(labelText: l.cashCollected),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        TextButton(
          onPressed: () {
            final value = double.tryParse(_amount.text.trim());
            if (value != null && value >= 0 && value <= 1000000) {
              Navigator.pop(context, (value * 100).round());
            }
          },
          child: Text(l.completeJob),
        ),
      ],
    );
  }
}
