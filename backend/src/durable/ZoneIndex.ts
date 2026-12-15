import { DurableObject } from 'cloudflare:workers';

/** One per city: live positions and job claims of providers. Built in M2. */
export class ZoneIndex extends DurableObject<Env> {}
