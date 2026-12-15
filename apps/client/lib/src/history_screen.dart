import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

/// Past jobs, newest first, a page at a time. A finished job can still be rated here.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _jobs = <JobSummary>[];
  int? _next = 0;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final offset = _next;
    if (_loading || offset == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(apiProvider).jobHistory(offset: offset);
      _jobs.addAll(page.items);
      _next = page.nextOffset;
    } on Exception catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _rate(JobSummary job) async {
    final sent = await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (_) => _RateScreen(job: job)));
    if (sent != true) return;
    _jobs.clear();
    _next = 0;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.history)),
      body: ListView(
        children: [
          for (final job in _jobs)
            ListTile(
              leading: Icon(serviceIcon(job.service)),
              title: Text(serviceName(l, job.service)),
              subtitle: Text(
                [
                  statusTitle(l, job.status),
                  dates.formatMediumDate(job.createdAt),
                  if (job.finalPrice != null) money(job.finalPrice!),
                  if (job.myStars != null) '★ ${job.myStars}',
                ].join(' · '),
              ),
              onTap: job.status == JobStatus.completed && job.myStars == null
                  ? () => _rate(job)
                  : null,
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            ListTile(
              title: Text(errorText(l, _error!)),
              trailing: TextButton(onPressed: _load, child: Text(l.retry)),
            )
          else if (_jobs.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: Text(l.noHistory)),
            )
          else if (_next != null)
            TextButton(onPressed: _load, child: Text(l.loadMore)),
        ],
      ),
    );
  }
}

class _RateScreen extends ConsumerWidget {
  const _RateScreen({required this.job});

  final JobSummary job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(serviceName(l, job.service))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          RatingForm(
            title: l.rateProvider,
            onSend: (stars, comment) async {
              await ref.read(apiProvider).rate(job.id, stars, comment: comment);
              if (context.mounted) Navigator.of(context).pop(true);
            },
          ),
        ],
      ),
    );
  }
}
