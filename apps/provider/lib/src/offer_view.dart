import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

/// The incoming job offer with its 20 second countdown.
class OfferView extends StatefulWidget {
  const OfferView({super.key, required this.job, required this.onAction, this.from});

  final Job job;
  final Position2? from;
  final Future<void> Function(JobAction action) onAction;

  @override
  State<OfferView> createState() => _OfferViewState();
}

class _OfferViewState extends State<OfferView> {
  static const _total = 20;
  late int _left = _remaining();
  Timer? _timer;

  int _remaining() {
    final expires = widget.job.offerExpiresAt;
    if (expires == null) return 0;
    // The phone's clock may differ from the server's, so never show more than the limit.
    return expires.difference(DateTime.now()).inSeconds.clamp(0, _total);
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _left = _remaining());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final job = widget.job;
    final from = widget.from;
    return MapAndSheet(
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 56,
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(value: _left / _total, strokeWidth: 5),
                  Center(child: Text('${_left}s', textDirection: TextDirection.ltr)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.incomingOffer, style: text.labelMedium),
                  Text(
                    serviceName(l, job.service),
                    style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            if (job.urgent)
              Badge(
                label: Text(l.urgentBadge),
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
          ],
        ),
        const SizedBox(height: 16),
        KitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (job.vehicle != null) Text(job.vehicle!, style: text.titleMedium),
              if (job.pickupNote != null) Text(job.pickupNote!),
              if (job.notes != null) Text(job.notes!),
              if (from != null)
                Text(
                  l.distanceAway(distanceKm(from, (lat: job.lat, lng: job.lng)).toStringAsFixed(1)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => widget.onAction(JobAction.decline),
                child: Text(l.decline),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: BusyButton(
                label: l.accept,
                onPressed: () => widget.onAction(JobAction.accept),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
