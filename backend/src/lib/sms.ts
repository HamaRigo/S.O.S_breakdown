import type { AppEnv } from '../env';

/** No SMS provider has been chosen yet, so only local development can "send". */
export async function sendSms(env: AppEnv, phone: string, text: string): Promise<boolean> {
  if (env.SMS_DEV_LOG !== 'true') return false;
  console.log(`[dev sms] ${phone}: ${text}`);
  return true;
}
