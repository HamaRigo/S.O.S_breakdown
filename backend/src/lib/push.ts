import type { AppEnv } from '../env';
import { connect } from './db';
import { type PushMessage, sendPush, type ServiceAccount } from './fcm';

export type App = 'client' | 'provider';
type Lang = 'ar' | 'en';

/** Kept free of names, plates and places: a notification can show on a locked phone. */
const TEXTS = {
  offer: {
    en: ['New job offer', 'Open the app to accept or decline.'],
    ar: ['عرض طلب جديد', 'افتح التطبيق للقبول أو الرفض.'],
  },
  on_the_way: {
    en: ['Help is on the way', 'A provider accepted your request.'],
    ar: ['المساعدة في الطريق', 'قبل مزود الخدمة طلبك.'],
  },
  arrived: {
    en: ['Your provider has arrived', 'Look for them near your car.'],
    ar: ['وصل مزود الخدمة', 'ابحث عنه بالقرب من سيارتك.'],
  },
  completed: {
    en: ['Job completed', 'Thank you.'],
    ar: ['اكتمل الطلب', 'شكراً لك.'],
  },
  no_provider_found: {
    en: ['No provider found', 'Open the app to try again.'],
    ar: ['لم نجد مزوداً', 'افتح التطبيق للمحاولة مرة أخرى.'],
  },
  searching_again: {
    en: ['Finding another provider', 'Your provider had to cancel.'],
    ar: ['نبحث عن مزود آخر', 'اضطر مزود الخدمة إلى الإلغاء.'],
  },
  cancelled_by_client: {
    en: ['Job cancelled', 'The client cancelled this job.'],
    ar: ['أُلغي الطلب', 'ألغى العميل هذا الطلب.'],
  },
} satisfies Record<string, Record<Lang, [string, string]>>;

export type Notice = keyof typeof TEXTS;

const words = (notice: Notice, lang: Lang) => {
  const [title, body] = TEXTS[notice][lang];
  return { title, body };
};

/** Android gets data only, so the app draws its own alert. iOS needs the alert here. */
export const offerMessage = (jobId: string, expiresAt: number) => (lang: Lang): PushMessage => ({
  data: { type: 'job_offer', jobId, expiresAt: String(expiresAt) },
  android: { priority: 'HIGH', ttl: '20s' },
  apns: {
    headers: {
      'apns-push-type': 'alert', 'apns-priority': '10',
      'apns-expiration': String(Math.floor(expiresAt / 1000)),
    },
    payload: {
      aps: {
        alert: words('offer', lang), sound: 'default',
        'interruption-level': 'time-sensitive', category: 'JOB_OFFER',
      },
    },
  },
});

/** Tells the app to take down an offer it may still be showing. */
export const offerClosedMessage = (jobId: string) => (): PushMessage => ({
  data: { type: 'offer_closed', jobId },
  android: { priority: 'HIGH' },
  apns: {
    headers: { 'apns-push-type': 'background', 'apns-priority': '5' },
    payload: { aps: { 'content-available': 1 } },
  },
});

export const statusMessage = (jobId: string, status: string, notice: Notice) =>
  (lang: Lang): PushMessage => ({
    data: { type: 'job_status', jobId, status },
    notification: words(notice, lang),
    android: { priority: 'HIGH' },
    apns: {
      headers: { 'apns-push-type': 'alert', 'apns-priority': '10' },
      payload: { aps: { sound: 'default' } },
    },
  });

/**
 * Sends to every phone this user has for one app, in their language. Never throws: a
 * missed push must not stop dispatch, and the apps also refresh by themselves.
 */
export async function pushTo(
  env: AppEnv, userId: string, app: App, build: (lang: Lang) => PushMessage,
): Promise<void> {
  if (!env.FCM_SERVICE_ACCOUNT_JSON) return;
  let db: ReturnType<typeof connect> | undefined;
  try {
    const account = JSON.parse(env.FCM_SERVICE_ACCOUNT_JSON) as ServiceAccount;
    db = connect(env);
    const devices = await db<{ id: string; fcm_token: string; lang: Lang }[]>`
      select d.id, d.fcm_token, u.lang from devices d join users u on u.id = d.user_id
      where d.user_id = ${userId} and d.app = ${app}`;
    for (const d of devices) {
      if (await sendPush(account, d.fcm_token, build(d.lang)) === 'gone') {
        await db`delete from devices where id = ${d.id}`;
      }
    }
  } catch (e) {
    console.error('Push failed', e);
  } finally {
    await db?.end({ timeout: 1 });
  }
}
