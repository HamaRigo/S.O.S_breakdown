import { DurableObject } from 'cloudflare:workers';

export type ContactCopy = {
  firstName: string | null;
  contacts: { name: string; phone: string }[];
};

/** One per city: SOS log, contact copies, alarms, share links. SOS handling is built in M6. */
export class SosInbox extends DurableObject<Env> {
  async setContacts(userId: string, copy: ContactCopy): Promise<void> {
    await this.ctx.storage.put(`contacts:${userId}`, copy);
  }

  async getContacts(userId: string): Promise<ContactCopy | null> {
    return (await this.ctx.storage.get<ContactCopy>(`contacts:${userId}`)) ?? null;
  }
}
