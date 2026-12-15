import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

import 'cars_screen.dart';
import 'contacts_screen.dart';

/// A menu for now. The home map replaces it in M4.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    return Scaffold(
      appBar: AppBar(
        title: Text(l.clientAppTitle),
        actions: [
          IconButton(
            tooltip: l.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.directions_car),
            title: Text(l.myCars),
            onTap: () => open(const CarsScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.contact_phone),
            title: Text(l.emergencyContacts),
            onTap: () => open(const ContactsScreen()),
          ),
        ],
      ),
    );
  }
}
