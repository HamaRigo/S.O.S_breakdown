import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

import 'cars_screen.dart';

/// "Where do you need help?": pick the car and the issue, then ask.
class RequestView extends ConsumerStatefulWidget {
  const RequestView({super.key, required this.onRequested});

  final void Function(String jobId) onRequested;

  @override
  ConsumerState<RequestView> createState() => _RequestViewState();
}

class _RequestViewState extends ConsumerState<RequestView> {
  final _landmark = TextEditingController();
  final _destination = TextEditingController();
  String _service = 'flat_tyre';
  String? _vehicleId;
  bool _needsFlatbed = false;
  bool _urgent = false;

  @override
  void dispose() {
    _landmark.dispose();
    _destination.dispose();
    super.dispose();
  }

  Future<void> _request(String vehicleId) async {
    await tryAction(context, () async {
      // Asked for only now, when it is needed (AGENTS.md §9).
      final at = await ref.read(locationProvider)();
      final destination = _destination.text.trim();
      final id = await ref
          .read(apiProvider)
          .createJob(
            JobRequest(
              service: _service,
              vehicleId: vehicleId,
              lat: at.lat,
              lng: at.lng,
              pickupNote: _landmark.text.trim(),
              notes: _service == 'tow' ? destination : null,
              needsFlatbed: _service == 'tow' && _needsFlatbed,
              urgent: _urgent,
            ),
          );
      widget.onRequested(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final cars = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    final car = cars.where((c) => c.id == _vehicleId).firstOrNull ?? cars.firstOrNull;

    return MapAndSheet(
      footer: car == null
          ? null
          : BusyButton(label: l.requestHelp, onPressed: () => _request(car.id)),
      children: [
        Text(l.whereHelp, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        Text(l.usingLocation, style: text.bodyMedium),
        const SizedBox(height: 12),
        if (car == null)
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: Text(l.addCarFirst),
            onPressed: () async {
              await Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => const AddCarScreen()));
              ref.invalidate(vehiclesProvider);
            },
          )
        else
          DropdownButtonFormField<String>(
            key: ValueKey(car.id),
            initialValue: car.id,
            isExpanded: true,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.directions_car)),
            items: [
              for (final c in cars)
                DropdownMenuItem(value: c.id, child: Text('${c.make} ${c.model} · ${c.plate}')),
            ],
            onChanged: (id) => setState(() => _vehicleId = id),
          ),
        const SizedBox(height: 16),
        Text(l.selectService, style: text.titleMedium),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final id in ProviderProfile.allServices)
                SizedBox(
                  width: (box.maxWidth - 12) / 2,
                  child: _ServiceTile(
                    id: id,
                    selected: id == _service,
                    onTap: () => setState(() => _service = id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_service == 'tow') ...[
          TextField(
            key: const Key('destination'),
            controller: _destination,
            maxLength: 200,
            decoration: InputDecoration(labelText: l.towDestination, counterText: ''),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.needsFlatbed),
            value: _needsFlatbed,
            onChanged: (v) => setState(() => _needsFlatbed = v),
          ),
        ],
        const SizedBox(height: 4),
        TextField(
          key: const Key('landmark'),
          controller: _landmark,
          maxLength: 200,
          decoration: InputDecoration(hintText: l.landmarkHint, hintMaxLines: 2, counterText: ''),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.urgent),
          subtitle: Text(l.urgentHint),
          value: _urgent,
          onChanged: (v) => setState(() => _urgent = v),
        ),
      ],
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.id, required this.selected, required this.onTap});

  final String id;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = selected ? colors.onSecondaryContainer : colors.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? colors.secondaryContainer : colors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? colors.secondary : colors.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            // Room for two lines, so neighbouring tiles stay the same height.
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    serviceName(AppLocalizations.of(context), id),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(color: foreground),
                  ),
                ),
                Icon(serviceIcon(id), color: selected ? foreground : colors.secondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
