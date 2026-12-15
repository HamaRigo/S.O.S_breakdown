/**
 * A Durable Object has only one alarm (AGENTS.md §6.7). This keeps any number of timers
 * in its storage and points the alarm at the earliest.
 */
export class Timers {
  constructor(private readonly storage: DurableObjectStorage) {
    storage.sql.exec(`create table if not exists timers (
      kind text not null, ref text not null default '', due_at integer not null,
      primary key (kind, ref))`);
  }

  /** Sets or moves a timer. Call `arm` afterwards. */
  set(kind: string, delayMs: number, ref = ''): void {
    this.storage.sql.exec(
      'insert or replace into timers (kind, ref, due_at) values (?, ?, ?)',
      kind, ref, Date.now() + delayMs);
  }

  cancel(kind: string, ref = ''): void {
    this.storage.sql.exec('delete from timers where kind = ? and ref = ?', kind, ref);
  }

  async arm(): Promise<void> {
    const { due } = this.storage.sql.exec<{ due: number | null }>(
      'select min(due_at) as due from timers').one();
    if (due === null) await this.storage.deleteAlarm();
    else await this.storage.setAlarm(due);
  }

  /** Runs what is due. Handlers can run twice, so they must be safe to repeat. */
  async run(handler: (kind: string, ref: string) => Promise<void>): Promise<void> {
    const due = this.storage.sql.exec<{ kind: string; ref: string; due_at: number }>(
      'select kind, ref, due_at from timers where due_at <= ? order by due_at', Date.now()).toArray();
    for (const t of due) {
      try {
        await handler(t.kind, t.ref);
        // Keep the timer if the handler moved it.
        this.storage.sql.exec(
          'delete from timers where kind = ? and ref = ? and due_at = ?', t.kind, t.ref, t.due_at);
      } catch (e) {
        console.error(`Timer ${t.kind} failed`, e);
        this.set(t.kind, 5_000, t.ref);
      }
    }
    await this.arm();
  }
}
