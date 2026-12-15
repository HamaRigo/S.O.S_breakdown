import 'dart:async';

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
  StreamSubscription<JobEvent>? _events;
  Position2? _provider;
  Duration? _eta;
  bool _loading = false;
  bool _stale = false;

  @override
  void initState() {
    super.initState();
    _events = ref.read(apiProvider).jobEvents(widget.jobId).listen(_onEvent);
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  void _onEvent(JobEvent event) {
    switch (event) {
      case JobStatusEvent():
        // The details that go with the new status come from the API.
        unawaited(_refresh().onError((e, _) => debugPrint('Refresh failed: $e')));
      case ProviderPositionEvent(:final lat, :final lng):
        setState(() => _provider = (lat: lat, lng: lng));
      case EtaEvent(:final eta):
        setState(() => _eta = eta);
    }
  }

  /// One load at a time, so an older answer never replaces a newer one.
  Future<void> _refresh() async {
    if (_loading) {
      _stale = true;
      return;
    }
    _loading = true;
    try {
      do {
        _stale = false;
        final job = await ref.read(apiProvider).job(widget.jobId);
        if (!mounted) return;
        widget.onLoaded();
        setState(() {
          // Where a provider was says nothing about the next one.
          if (job.other == null) {
            _provider = null;
            _eta = null;
          }
          _job = job;
        });
      } while (_stale);
    } finally {
      _loading = false;
    }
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
      // The live connection brings changes at once. This covers it being down.
      interval: const Duration(seconds: 10),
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
    final title = statusTitle(l, status);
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
        if (status == JobStatus.onTheWay && (_eta != null || _provider != null)) ...[
          const SizedBox(height: 12),
          Text(
            _eta != null
                ? l.etaMinutes('${(_eta!.inSeconds / 60).ceil()}')
                : l.distanceAway(
                    distanceKm(_provider!, (lat: job.lat, lng: job.lng)).toStringAsFixed(1),
                  ),
            style: text.titleMedium,
          ),
        ],
        if (status == JobStatus.completed && job.finalPrice != null) ...[
          const SizedBox(height: 12),
          Text(l.payCash(money(job.finalPrice!)), style: text.titleLarge),
          if (job.paid) Text(l.paymentConfirmed),
        ],
        if (status == JobStatus.completed) ...[
          const SizedBox(height: 16),
          if (job.myStars == null)
            RatingForm(
              title: l.rateProvider,
              onSend: (stars, comment) async {
                await ref.read(apiProvider).rate(job.id, stars, comment: comment);
                await _refresh();
              },
            )
          else
            Text(l.thanksRating),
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
                      if (provider.rating case final rating?)
                        Text('★ ${rating.toStringAsFixed(1)}'),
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
