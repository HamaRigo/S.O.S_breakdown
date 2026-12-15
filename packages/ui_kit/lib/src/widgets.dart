import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'l10n/app_localizations.dart';

String errorText(AppLocalizations l, Object error) => switch (error) {
  ApiException(code: 'NETWORK') => l.errorNetwork,
  ApiException(code: 'INVALID_INPUT') => l.errorInvalidInput,
  ApiException(code: 'INVALID_CODE') => l.errorInvalidCode,
  ApiException(code: 'TOO_MANY_REQUESTS') => l.errorTooManyRequests,
  ApiException(code: 'TOO_MANY_CONTACTS') => l.errorTooManyContacts,
  ApiException(code: 'IN_USE') => l.errorInUse,
  ApiException(code: 'TOO_FAR' || 'NO_RECENT_LOCATION') => l.errorTooFar,
  ApiException(code: 'JOB_TAKEN' || 'PROVIDER_UNAVAILABLE' || 'NOT_ALLOWED') => l.errorJobTaken,
  ApiException(code: 'JOB_ALREADY_OPEN') => l.errorJobOpen,
  ApiException(code: 'ON_A_JOB') => l.errorOnJob,
  ApiException(code: 'NOT_APPROVED') => l.errorNotApproved,
  LocationUnavailable() => l.errorLocation,
  _ => l.errorGeneric,
};

/// Runs an action and shows its error, if any. Returns whether it succeeded.
Future<bool> tryAction(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  try {
    await action();
    return true;
  } on Exception catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    return false;
  }
}

/// A button that cannot be pressed again while its action runs.
class BusyButton extends StatefulWidget {
  const BusyButton({super.key, required this.label, required this.onPressed});

  final String label;
  final Future<void> Function() onPressed;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: _busy
          ? null
          : () async {
              setState(() => _busy = true);
              try {
                await widget.onPressed();
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
      child: Text(widget.label),
    );
  }
}

/// Loading spinner, error with a retry button, or the data.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.value, required this.onRetry, required this.builder});

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return value.when(
      skipLoadingOnRefresh: false,
      data: builder,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(errorText(l, error)),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: Text(l.retry)),
          ],
        ),
      ),
    );
  }
}
