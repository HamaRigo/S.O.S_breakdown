import { DurableObject } from 'cloudflare:workers';

/** One per job: status, offers, timers, sockets. Built in M2. */
export class JobRoom extends DurableObject<Env> {}
