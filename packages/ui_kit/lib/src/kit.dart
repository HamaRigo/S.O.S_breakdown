import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'l10n/app_localizations.dart';
import 'widgets.dart';

String serviceName(AppLocalizations l, String id) => switch (id) {
  'tow' => l.serviceTow,
  'battery' => l.serviceBattery,
  'flat_tyre' => l.serviceFlatTyre,
  'fuel' => l.serviceFuel,
  'lockout' => l.serviceLockout,
  'mechanic' => l.serviceMechanic,
  _ => id,
};

String statusTitle(AppLocalizations l, JobStatus status) => switch (status) {
  JobStatus.searching || JobStatus.offered || JobStatus.cancelledByProvider => l.searchingTitle,
  JobStatus.onTheWay => l.onTheWayTitle,
  JobStatus.arrived => l.arrivedTitle,
  JobStatus.inService => l.inServiceTitle,
  JobStatus.inTransit => l.inTransitTitle,
  JobStatus.completed => l.completedTitle,
  JobStatus.cancelledByClient => l.cancelledTitle,
  JobStatus.noProviderFound => l.noProviderTitle,
};

IconData serviceIcon(String id) => switch (id) {
  'tow' => Icons.local_shipping,
  'battery' => Icons.battery_charging_full,
  'flat_tyre' => Icons.tire_repair,
  'fuel' => Icons.local_gas_station,
  'lockout' => Icons.key_off,
  _ => Icons.car_repair,
};

/// Money is stored in the smallest unit. The currency is chosen with the launch country.
String money(int minorUnits) => (minorUnits / 100).toStringAsFixed(2);

/// The always-visible SOS button.
class SosPill extends ConsumerWidget {
  const SosPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: colors.error,
          foregroundColor: colors.onError,
          minimumSize: const Size(0, 36),
          shape: const StadiumBorder(),
        ),
        icon: const Icon(Icons.emergency_share, size: 18),
        label: Text(l.sos),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          builder: (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.sosTitle, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(l.sosBody),
                  const SizedBox(height: 8),
                  Text(l.sosDisclaimer, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    ),
                    icon: const Icon(Icons.call),
                    label: Text(l.callEmergency(emergencyNumber)),
                    onPressed: () =>
                        ref.read(launcherProvider)(Uri(scheme: 'tel', path: emergencyNumber)),
                  ),
                  TextButton(onPressed: () => Navigator.pop(context), child: Text(l.close)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Stands in for the map until there is a Maps key. It shows no real positions.
class MapPlaceholder extends StatelessWidget {
  const MapPlaceholder({super.key, this.icon = Icons.directions_car});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _Streets(colors.surfaceContainerHigh, colors.surfaceContainerLowest),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              backgroundColor: colors.tertiary,
              foregroundColor: colors.onTertiary,
              child: Icon(icon),
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(context).mapSoon,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Streets extends CustomPainter {
  const _Streets(this.ground, this.road);

  final Color ground;
  final Color road;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final paint = Paint()
      ..color = road
      ..strokeWidth = 10;
    for (var y = 36.0; y < size.height; y += 92) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 24), paint);
    }
    for (var x = 48.0; x < size.width; x += 118) {
      canvas.drawLine(Offset(x, 0), Offset(x - 30, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_Streets old) => old.ground != ground || old.road != road;
}

/// Map above, rounded action sheet below. The sheet scrolls when space is short.
class MapAndSheet extends StatelessWidget {
  const MapAndSheet({
    super.key,
    required this.children,
    this.footer,
    this.icon = Icons.directions_car,
  });

  final List<Widget> children;

  /// Stays visible below the scrolling part: the screen's main action.
  final Widget? footer;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          Expanded(
            child: SizedBox(
              width: double.infinity,
              child: MapPlaceholder(icon: icon),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight * 0.75),
            child: Material(
              color: colors.surfaceContainerLowest,
              shape: RoundedRectangleBorder(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                side: BorderSide(color: colors.outlineVariant),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      ),
                    ),
                    if (footer != null)
                      Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: footer),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A rounded card with a hairline border.
class KitCard extends StatelessWidget {
  const KitCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: child,
    );
  }
}

/// The bar-style progress from the tracking design. `done` counts filled steps.
class ProgressSteps extends StatelessWidget {
  const ProgressSteps({super.key, required this.labels, required this.done});

  final List<String> labels;
  final int done;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final (i, label) in labels.indexed)
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < done ? colors.primary : colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(label, style: Theme.of(context).textTheme.labelMedium),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Calls `onTick` now and then every `interval`, never overlapping itself.
class Poller extends StatefulWidget {
  const Poller({super.key, required this.interval, required this.onTick, required this.child});

  final Duration interval;
  final Future<void> Function() onTick;
  final Widget child;

  @override
  State<Poller> createState() => _PollerState();
}

class _PollerState extends State<Poller> {
  Timer? _timer;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
  }

  Future<void> _tick() async {
    if (_running || !mounted) return;
    _running = true;
    try {
      await widget.onTick();
    } on Exception catch (e) {
      // The next tick tries again. Actions the user takes report their own errors.
      debugPrint('Refresh failed: $e');
    } finally {
      _running = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Five stars and an optional comment.
class RatingForm extends StatefulWidget {
  const RatingForm({super.key, required this.title, required this.onSend});

  final String title;
  final Future<void> Function(int stars, String? comment) onSend;

  @override
  State<RatingForm> createState() => _RatingFormState();
}

class _RatingFormState extends State<RatingForm> {
  final _comment = TextEditingController();
  int _stars = 0;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                tooltip: l.starsOfFive('$i'),
                isSelected: i <= _stars,
                iconSize: 32,
                icon: const Icon(Icons.star_border),
                selectedIcon: const Icon(Icons.star),
                onPressed: () => setState(() => _stars = i),
              ),
          ],
        ),
        if (_stars > 0) ...[
          TextField(
            controller: _comment,
            maxLength: 500,
            decoration: InputDecoration(labelText: l.commentOptional, counterText: ''),
          ),
          const SizedBox(height: 8),
          BusyButton(
            label: l.sendRating,
            onPressed: () => tryAction(context, () {
              final comment = _comment.text.trim();
              return widget.onSend(_stars, comment.isEmpty ? null : comment);
            }),
          ),
        ],
      ],
    );
  }
}
