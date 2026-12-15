import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

final contactsProvider = FutureProvider.autoDispose<List<EmergencyContact>>(
  (ref) => ref.watch(apiProvider).emergencyContacts(),
);

class ContactsScreen extends ConsumerWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.emergencyContacts)),
      floatingActionButton: FloatingActionButton(
        tooltip: l.addContact,
        onPressed: () async {
          await showDialog<void>(context: context, builder: (_) => const AddContactDialog());
          ref.invalidate(contactsProvider);
        },
        child: const Icon(Icons.add),
      ),
      body: AsyncView(
        value: ref.watch(contactsProvider),
        onRetry: () => ref.invalidate(contactsProvider),
        builder: (contacts) => contacts.isEmpty
            ? Center(child: Text(l.noContacts))
            : ListView(
                children: [
                  for (final contact in contacts)
                    ListTile(
                      title: Text(contact.name),
                      subtitle: Text(contact.phone, textDirection: TextDirection.ltr),
                      trailing: IconButton(
                        tooltip: l.delete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await tryAction(
                            context,
                            () => ref.read(apiProvider).deleteEmergencyContact(contact.id),
                          );
                          ref.invalidate(contactsProvider);
                        },
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class AddContactDialog extends ConsumerStatefulWidget {
  const AddContactDialog({super.key});

  @override
  ConsumerState<AddContactDialog> createState() => _AddContactDialogState();
}

class _AddContactDialogState extends ConsumerState<AddContactDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final contact = EmergencyContact(name: _name.text.trim(), phone: _phone.text.trim());
    final saved = await tryAction(
      context,
      () => ref.read(apiProvider).addEmergencyContact(contact),
    );
    if (saved && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // A dialog has its own Scaffold so that errors show above it.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Builder(
          builder: (context) => AlertDialog(
            title: Text(l.addContact),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('contactName'),
                  controller: _name,
                  decoration: InputDecoration(labelText: l.nameLabel),
                ),
                TextField(
                  key: const Key('contactPhone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: l.phoneLabel, helperText: l.phoneHint),
                ),
              ],
            ),
            actions: [BusyButton(label: l.save, onPressed: _save)],
          ),
        ),
      ),
    );
  }
}
