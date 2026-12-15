import { describe, expect, it, vi } from 'vitest';
import { rankByDrivingTime } from '../src/lib/routes-api';

const near = { id: 'near', lat: 25.001, lng: 51 };
const far = { id: 'far', lat: 25.01, lng: 51 };
const pickup = { lat: 25, lng: 51 };
const ids = (list: { id: string }[]) => list.map((c) => c.id);

describe('rankByDrivingTime', () => {
  it('orders by driving time and asks only for the fields it needs', async () => {
    const fetcher = vi.fn(async (_url: RequestInfo | URL, _init?: RequestInit) =>
      Response.json([
        { duration: '600s', condition: 'ROUTE_EXISTS' },
        { originIndex: 1, duration: '90s', condition: 'ROUTE_EXISTS' },
      ]));
    const ranked = await rankByDrivingTime('key', [near, far], pickup, fetcher as typeof fetch);
    expect(ids(ranked)).toEqual(['far', 'near']);
    const headers = fetcher.mock.calls[0]![1]!.headers as Record<string, string>;
    expect(headers['X-Goog-FieldMask']).toBe(
      'originIndex,destinationIndex,duration,distanceMeters,condition');
  });

  it('keeps the straight-line order without a key or when the call fails', async () => {
    vi.spyOn(console, 'error').mockImplementation(() => {});
    const broken = (async () => new Response('', { status: 500 })) as typeof fetch;
    expect(ids(await rankByDrivingTime(undefined, [near, far], pickup, broken))).toEqual(['near', 'far']);
    expect(ids(await rankByDrivingTime('key', [near, far], pickup, broken))).toEqual(['near', 'far']);
  });
});
