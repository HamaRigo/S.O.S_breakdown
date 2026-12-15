import type { Point } from './geo';

const URL = 'https://routes.googleapis.com/distanceMatrix/v2:computeRouteMatrix';
const FIELDS = 'originIndex,destinationIndex,duration,distanceMeters,condition';

type Element = { originIndex?: number; duration?: string; condition?: string };

const waypoint = ({ lat, lng }: Point) => ({
  waypoint: { location: { latLng: { latitude: lat, longitude: lng } } },
});

/** Driving time between two points, or null without a key or if the call fails. */
export async function drivingSeconds(
  apiKey: string | undefined,
  from: Point,
  to: Point,
  fetcher: typeof fetch = fetch,
): Promise<number | null> {
  if (!apiKey) return null;
  try {
    const [first] = await matrix(apiKey, [from], to, fetcher);
    return first?.condition === 'ROUTE_EXISTS' && first.duration
      ? Math.round(Number.parseFloat(first.duration))
      : null;
  } catch (e) {
    console.error('Arrival time lookup failed', e);
    return null;
  }
}

async function matrix(
  apiKey: string, origins: Point[], destination: Point, fetcher: typeof fetch,
): Promise<Element[]> {
  const res = await fetcher(URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': apiKey,
      'X-Goog-FieldMask': FIELDS,
    },
    body: JSON.stringify({
      origins: origins.map(waypoint),
      destinations: [waypoint(destination)],
      travelMode: 'DRIVE',
      routingPreference: 'TRAFFIC_AWARE',
    }),
    signal: AbortSignal.timeout(3000),
  });
  if (!res.ok) throw new Error(`Routes API ${res.status}`);
  return res.json<Element[]>();
}

/**
 * Sorts candidates by driving time to the pickup. Without an API key, or if the call
 * fails, the straight-line order they arrived in is kept, so dispatch never stalls.
 */
export async function rankByDrivingTime<T extends Point>(
  apiKey: string | undefined,
  candidates: T[],
  pickup: Point,
  fetcher: typeof fetch = fetch,
): Promise<T[]> {
  if (!apiKey || candidates.length < 2) return candidates;
  try {
    const seconds = candidates.map(() => Number.POSITIVE_INFINITY);
    for (const e of await matrix(apiKey, candidates, pickup, fetcher)) {
      if (e.condition !== 'ROUTE_EXISTS' || !e.duration) continue;
      // Protobuf JSON leaves out zero values, including index 0.
      seconds[e.originIndex ?? 0] = Number.parseFloat(e.duration);
    }
    return candidates
      .map((candidate, i) => ({ candidate, time: seconds[i]!, i }))
      .sort((a, b) => (a.time === b.time ? a.i - b.i : a.time - b.time))
      .map((x) => x.candidate);
  } catch (e) {
    console.error('Ranking by driving time failed', e);
    return candidates;
  }
}
