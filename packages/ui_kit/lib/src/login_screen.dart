import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'session.dart';
import 'widgets.dart';

/// Phone number, then the one-time code.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final phone = _phone.text.replaceAll(RegExp(r'[\s-]'), '');
    final sent = await tryAction(context, () => ref.read(apiProvider).requestCode(phone));
    if (sent && mounted) setState(() => _sentTo = phone);
  }

  Future<void> _verify() async {
    final lang = Localizations.localeOf(context).languageCode;
    await tryAction(
      context,
      () => ref.read(sessionProvider.notifier).verify(_sentTo!, _code.text, lang),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sentTo = _sentTo;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 48),
            if (sentTo == null) ...[
              TextField(
                key: const Key('phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                // Phone numbers read left to right in every language.
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: InputDecoration(labelText: l.phoneLabel, helperText: l.phoneHint),
              ),
              const SizedBox(height: 16),
              BusyButton(label: l.sendCode, onPressed: _send),
            ] else ...[
              Text(sentTo, textDirection: TextDirection.ltr, textAlign: TextAlign.center),
              TextField(
                key: const Key('code'),
                controller: _code,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 6,
                decoration: InputDecoration(labelText: l.codeLabel),
              ),
              BusyButton(label: l.verifyCode, onPressed: _verify),
              TextButton(
                onPressed: () => setState(() {
                  _sentTo = null;
                  _code.clear();
                }),
                child: Text(l.changeNumber),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
