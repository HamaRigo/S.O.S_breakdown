import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

/// After completion: take the cash, then confirm it.
class CashView extends StatelessWidget {
  const CashView({super.key, required this.job, required this.onConfirm});

  final Job job;
  final Future<void> Function() onConfirm;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return MapAndSheet(
      footer: BusyButton(label: l.confirmCash, onPressed: onConfirm),
      children: [
        Text(l.jobNumber(job.number), style: text.labelMedium),
        Text(l.completedTitle, style: text.titleMedium),
        const SizedBox(height: 12),
        Text(
          l.collectCash(money(job.finalPrice ?? 0)),
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class RateClientView extends StatelessWidget {
  const RateClientView({super.key, required this.job, required this.onSend, required this.onSkip});

  final Job job;
  final Future<void> Function(int stars, String? comment) onSend;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MapAndSheet(
      children: [
        RatingForm(key: ValueKey(job.id), title: l.rateClient, onSend: onSend),
        TextButton(onPressed: onSkip, child: Text(l.skip)),
      ],
    );
  }
}
