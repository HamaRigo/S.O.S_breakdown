import { DurableObject } from 'cloudflare:workers';

/** One per city: SOS log, contact copies, alarms, share links. Built in M6. */
export class SosInbox extends DurableObject<Env> {}
