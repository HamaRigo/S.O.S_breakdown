import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

final vehiclesProvider = FutureProvider.autoDispose<List<Vehicle>>(
  (ref) => ref.watch(apiProvider).vehicles(),
);

class CarsScreen extends ConsumerWidget {
  const CarsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.myCars)),
      floatingActionButton: FloatingActionButton(
        tooltip: l.addCar,
        onPressed: () async {
          await Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => const AddCarScreen()));
          ref.invalidate(vehiclesProvider);
        },
        child: const Icon(Icons.add),
      ),
      body: AsyncView(
        value: ref.watch(vehiclesProvider),
        onRetry: () => ref.invalidate(vehiclesProvider),
        builder: (cars) => cars.isEmpty
            ? Center(child: Text(l.noCars))
            : ListView(
                children: [
                  for (final car in cars)
                    ListTile(
                      title: Text('${car.make} ${car.model}'),
                      subtitle: Text('${car.colour} · ${car.plate}'),
                      trailing: IconButton(
                        tooltip: l.delete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await tryAction(
                            context,
                            () => ref.read(apiProvider).deleteVehicle(car.id),
                          );
                          ref.invalidate(vehiclesProvider);
                        },
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class AddCarScreen extends ConsumerStatefulWidget {
  const AddCarScreen({super.key});

  @override
  ConsumerState<AddCarScreen> createState() => _AddCarScreenState();
}

class _AddCarScreenState extends ConsumerState<AddCarScreen> {
  final _form = GlobalKey<FormState>();
  final _make = TextEditingController();
  final _model = TextEditingController();
  final _colour = TextEditingController();
  final _plate = TextEditingController();
  bool _isEv = false;

  @override
  void dispose() {
    for (final c in [_make, _model, _colour, _plate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final car = Vehicle(
      make: _make.text.trim(),
      model: _model.text.trim(),
      colour: _colour.text.trim(),
      plate: _plate.text.trim(),
      isEv: _isEv,
    );
    final saved = await tryAction(context, () => ref.read(apiProvider).addVehicle(car));
    if (saved && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget field(String name, TextEditingController controller, String label) => TextFormField(
      key: Key(name),
      controller: controller,
      decoration: InputDecoration(labelText: label),
      validator: (v) => (v ?? '').trim().isEmpty ? l.requiredField : null,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.addCar)),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              field('make', _make, l.carMake),
              field('model', _model, l.carModel),
              field('colour', _colour, l.carColour),
              field('plate', _plate, l.plateLabel),
              SwitchListTile(
                title: Text(l.electricCar),
                value: _isEv,
                onChanged: (v) => setState(() => _isEv = v),
              ),
              BusyButton(label: l.save, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
