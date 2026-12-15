import 'job_status.dart';

enum JobAction { accept, decline, arrived, start, loaded, complete, cancel }

enum JobActor { client, provider }

/// The status an action leads to, or null when it is not allowed.
///
/// Mirrors `backend/src/durable/transitions.ts`. Both are tested against
/// `test/transitions.json`. The server is the only one that changes a status; apps
/// use this to decide which buttons to show.
JobStatus? nextStatus(
  JobAction action,
  JobStatus from, {
  required JobActor actor,
  required bool isTow,
}) {
  if (action == JobAction.cancel) {
    return switch ((actor, from)) {
      (
        JobActor.client,
        JobStatus.searching ||
            JobStatus.offered ||
            JobStatus.onTheWay ||
            JobStatus.arrived ||
            JobStatus.inService,
      ) =>
        JobStatus.cancelledByClient,
      (JobActor.provider, JobStatus.onTheWay || JobStatus.arrived || JobStatus.inService) =>
        JobStatus.cancelledByProvider,
      _ => null,
    };
  }
  if (actor != JobActor.provider) return null;
  return switch ((action, from)) {
    (JobAction.accept, JobStatus.offered) => JobStatus.onTheWay,
    (JobAction.decline, JobStatus.offered) => JobStatus.searching,
    (JobAction.arrived, JobStatus.onTheWay) => JobStatus.arrived,
    (JobAction.start, JobStatus.arrived) => JobStatus.inService,
    (JobAction.loaded, JobStatus.inService) when isTow => JobStatus.inTransit,
    (JobAction.complete, JobStatus.inService) when !isTow => JobStatus.completed,
    (JobAction.complete, JobStatus.inTransit) when isTow => JobStatus.completed,
    _ => null,
  };
}
