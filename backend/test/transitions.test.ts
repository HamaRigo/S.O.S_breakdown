import { describe, expect, it } from 'vitest';
import cases from '../../packages/domain/test/transitions.json';
import { ACTIONS, nextStatus, STATUSES } from '../src/durable/transitions';

describe('job transitions', () => {
  it('allows exactly the cases shared with the Dart code', () => {
    const expected = cases.map((c) => `${c.action} ${c.actor} ${c.from} ${c.tow} ${c.to}`).sort();
    const actual: string[] = [];
    for (const action of ACTIONS) {
      for (const actor of ['client', 'provider'] as const) {
        for (const from of STATUSES) {
          for (const tow of [true, false]) {
            const to = nextStatus(action, from, actor, tow);
            if (to) actual.push(`${action} ${actor} ${from} ${tow} ${to}`);
          }
        }
      }
    }
    expect(actual.sort()).toEqual(expected);
  });
});
