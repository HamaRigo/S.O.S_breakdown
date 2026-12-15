import type { Context } from 'hono';
import { HTTPException } from 'hono/http-exception';

export function invalid(field: string): never {
  throw new HTTPException(400, {
    res: Response.json({ error: 'INVALID_INPUT', field }, { status: 400 }),
  });
}

export async function body(c: Context): Promise<Record<string, unknown>> {
  const value: unknown = await c.req.json().catch(() => null);
  if (typeof value !== 'object' || value === null || Array.isArray(value)) invalid('body');
  return value as Record<string, unknown>;
}

/** A required, trimmed string of at most `max` characters. */
export function text(value: unknown, field: string, max = 60): string {
  const s = typeof value === 'string' ? value.trim() : '';
  if (!s || s.length > max) invalid(field);
  return s;
}

export function coordinate(value: unknown, limit: number, field: string): number {
  if (typeof value !== 'number' || !(Math.abs(value) <= limit)) invalid(field);
  return value;
}

/** International format, such as +97455512345. */
export function phone(value: unknown, field = 'phone'): string {
  const s = typeof value === 'string' ? value.replace(/[\s-]/g, '') : '';
  if (!/^\+[1-9]\d{6,14}$/.test(s)) invalid(field);
  return s;
}

export function oneOf<T extends string>(value: unknown, allowed: readonly T[], field: string): T {
  if (!allowed.includes(value as T)) invalid(field);
  return value as T;
}

export function uuid(value: string | undefined): string {
  if (!value || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value)) {
    invalid('id');
  }
  return value;
}

/** Golden rule 7: every list is paged. */
export function page(c: Context): { limit: number; offset: number } {
  const limit = Math.min(Math.max(Number(c.req.query('limit')) || 20, 1), 100);
  const offset = Math.max(Math.floor(Number(c.req.query('offset')) || 0), 0);
  return { limit: Math.floor(limit), offset };
}

/** Takes rows fetched with `limit + 1` and reports whether another page exists. */
export function paged<T>(rows: readonly T[], { limit, offset }: { limit: number; offset: number }) {
  return { items: rows.slice(0, limit), nextOffset: rows.length > limit ? offset + limit : null };
}
