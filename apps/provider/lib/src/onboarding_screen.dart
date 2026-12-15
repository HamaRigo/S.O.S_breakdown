import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

/// Provider details. Document upload is added once file storage is enabled.
class OnboardingForm extends ConsumerStatefulWidget {
  const OnboardingForm({super.key, required this.onSaved, this.name, this.profile});

  final String? name;
  final ProviderProfile? profile;
  final VoidCallback onSaved;

  @override
  ConsumerState<OnboardingForm> createState() => _OnboardingFormState();
}

class _OnboardingFormState extends ConsumerState<OnboardingForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  late final _plate = TextEditingController(text: widget.profile?.truckPlate);
  late final _services = {...?widget.profile?.services};
  late String _truckType = widget.profile?.truckType ?? ProviderProfile.allTruckTypes.first;

  @override
  void dispose() {
    _name.dispose();
    _plate.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || _services.isEmpty) return;
    final saved = await tryAction(
      context,
      () => ref
          .read(apiProvider)
          .applyAsProvider(
            _name.text.trim(),
            ProviderProfile(
              services: _services.toList(),
              truckType: _truckType,
              truckPlate: _plate.text.trim(),
            ),
          ),
    );
    if (saved && mounted) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final serviceNames = {
      'tow': l.serviceTow,
      'battery': l.serviceBattery,
      'flat_tyre': l.serviceFlatTyre,
      'fuel': l.serviceFuel,
      'lockout': l.serviceLockout,
      'mechanic': l.serviceMechanic,
    };
    final truckNames = {
      'flatbed': l.truckFlatbed,
      'wheel_lift': l.truckWheelLift,
      'service_van': l.truckServiceVan,
    };
    String? required(String? v) => (v ?? '').trim().isEmpty ? l.requiredField : null;

    return Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.providerSignUp, style: Theme.of(context).textTheme.headlineSmall),
            TextFormField(
              key: const Key('name'),
              controller: _name,
              decoration: InputDecoration(labelText: l.nameLabel),
              validator: required,
            ),
            const SizedBox(height: 16),
            Text(l.servicesLabel),
            Wrap(
              spacing: 8,
              children: [
                for (final id in ProviderProfile.allServices)
                  FilterChip(
                    label: Text(serviceNames[id]!),
                    selected: _services.contains(id),
                    onSelected: (on) =>
                        setState(() => on ? _services.add(id) : _services.remove(id)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(l.truckTypeLabel),
            Wrap(
              spacing: 8,
              children: [
                for (final id in ProviderProfile.allTruckTypes)
                  ChoiceChip(
                    label: Text(truckNames[id]!),
                    selected: _truckType == id,
                    onSelected: (_) => setState(() => _truckType = id),
                  ),
              ],
            ),
            TextFormField(
              key: const Key('plate'),
              controller: _plate,
              decoration: InputDecoration(labelText: l.plateLabel),
              validator: required,
            ),
            const SizedBox(height: 24),
            BusyButton(label: l.submit, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
