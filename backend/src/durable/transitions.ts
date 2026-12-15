/** Mirrors `packages/domain/lib/src/transitions.dart`. Both are tested against the same cases. */
export const STATUSES = [
  'searching', 'offered', 'on_the_way', 'arrived', 'in_service', 'in_transit',
  'completed', 'cancelled_by_client', 'cancelled_by_provider', 'no_provider_found',
] as const;
export type JobStatus = (typeof STATUSES)[number];

export const ACTIONS = ['accept', 'decline', 'arrived', 'start', 'loaded', 'complete', 'cancel'] as const;
export type JobAction = (typeof ACTIONS)[number];
export type JobActor = 'client' | 'provider';

export const FINAL: readonly JobStatus[] = ['completed', 'cancelled_by_client', 'no_provider_found'];

export function nextStatus(
  action: JobAction, from: JobStatus, actor: JobActor, isTow: boolean,
): JobStatus | null {
  const is = (...statuses: JobStatus[]) => statuses.includes(from);
  if (action === 'cancel') {
    if (actor === 'client') {
      return is('searching', 'offered', 'on_the_way', 'arrived', 'in_service')
        ? 'cancelled_by_client' : null;
    }
    return is('on_the_way', 'arrived', 'in_service') ? 'cancelled_by_provider' : null;
  }
  if (actor !== 'provider') return null;
  switch (action) {
    case 'accept': return is('offered') ? 'on_the_way' : null;
    case 'decline': return is('offered') ? 'searching' : null;
    case 'arrived': return is('on_the_way') ? 'arrived' : null;
    case 'start': return is('arrived') ? 'in_service' : null;
    case 'loaded': return is('in_service') && isTow ? 'in_transit' : null;
    case 'complete': return is(isTow ? 'in_transit' : 'in_service') ? 'completed' : null;
  }
}
