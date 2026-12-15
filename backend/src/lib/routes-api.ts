import type { Point } from './geo';

const URL = 'https://routes.googleapis.com/distanceMatrix/v2:computeRouteMatrix';
const FIELDS = 'originIndex,destinationIndex,duration,distanceMeters,condition';

type Element = { originIndex?: number; duration?: string; condition?: string };

const waypoint = ({ lat, lng }: Point) => ({
  waypoint: { location: { latLng: { latitude: lat, longitude: lng } } },
});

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
    const res = await fetcher(URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': apiKey,
        'X-Goog-FieldMask': FIELDS,
      },
      body: JSON.stringify({
        origins: candidates.map(waypoint),
        destinations: [waypoint(pickup)],
        travelMode: 'DRIVE',
        routingPreference: 'TRAFFIC_AWARE',
      }),
      signal: AbortSignal.timeout(3000),
    });
    if (!res.ok) throw new Error(`Routes API ${res.status}`);

    const seconds = candidates.map(() => Number.POSITIVE_INFINITY);
    for (const e of await res.json<Element[]>()) {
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
