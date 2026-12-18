import type { SharedView } from '../durable/SosInbox';

const escape = (s: string) =>
  s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

function ago(ms: number): { en: string; ar: string } {
  const s = Math.max(0, Math.round(ms / 1000));
  if (s < 60) return { en: `${s} seconds ago`, ar: `قبل ${s} ثانية` };
  const m = Math.round(s / 60);
  if (m < 60) return { en: `${m} minutes ago`, ar: `قبل ${m} دقيقة` };
  const h = Math.round(m / 60);
  return { en: `${h} hours ago`, ar: `قبل ${h} ساعة` };
}

/**
 * The public page behind an SOS link. It shows only the first name, the latest position and
 * when it was recorded (AGENTS.md §8). It is never cached, never indexed, and loads nothing
 * from other sites, so opening it tells nobody else who is looking.
 */
export function renderSharePage(view: SharedView, now: number): string {
  const live = view.state === 'live';
  const who = view.firstName ? escape(view.firstName) : '';
  const age = ago(now - view.at);
  const map = `https://www.openstreetmap.org/?mlat=${view.lat}&mlon=${view.lng}#map=17/${view.lat}/${view.lng}`;
  const updated = new Date(view.at).toISOString().replace('T', ' ').slice(0, 19);
  const body = live
    ? `<h1>${who ? `${who} needs help` : 'Someone needs help'}</h1>
       <h1 lang="ar" dir="rtl">${who ? `${who} يحتاج إلى مساعدة` : 'شخص ما يحتاج إلى مساعدة'}</h1>
       <p class="pos">${view.lat.toFixed(5)}, ${view.lng.toFixed(5)}</p>
       <p><a href="${escape(map)}" rel="noreferrer">Open in map / فتح في الخريطة</a></p>
       <p>Last updated ${age.en} (${updated} UTC)</p>
       <p lang="ar" dir="rtl">آخر تحديث ${age.ar}</p>
       <p class="note">If this is an emergency, call your local emergency number. This app does not replace police or ambulance services.</p>
       <p class="note" lang="ar" dir="rtl">إذا كانت حالة طارئة فاتصل برقم الطوارئ. هذا التطبيق لا يغني عن خدمات الشرطة أو الإسعاف.</p>`
    : `<h1>This link is no longer active</h1>
       <h1 lang="ar" dir="rtl">انتهى هذا الرابط</h1>`;
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow">
${live ? '<meta http-equiv="refresh" content="20">' : ''}
<title>SOS</title>
<style>body{font:16px system-ui,sans-serif;max-width:32rem;margin:2rem auto;padding:0 1rem}
h1{font-size:1.4rem;margin:.2rem 0}.pos{font:1.2rem ui-monospace,monospace}.note{color:#555;font-size:.85rem}</style>
</head><body>${body}</body></html>`;
}
