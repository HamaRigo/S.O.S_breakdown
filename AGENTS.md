# AGENTS.md: Breakdown Roadside Assistance Platform

Instructions for coding agents (Claude Code, Codex, Cursor, etc.) building this project.
Read this file fully before writing code. Follow the milestones in order and tick them off as you finish them.

---

## 1. What we are building

An on-demand roadside assistance platform (similar to Uber, but for car breakdowns):

- **Client app** (Flutter, iOS + Android): the client picks a service and issue, shares their location, the nearest active provider is found, they track the provider live, then pay and rate. SOS is available at any time.
- **Provider app** (Flutter, iOS + Android): the provider goes online and receives a job popup (20 s to accept). After accepting, the status becomes "On the way" and a direction window opens showing the client's position and issue. The provider then marks Arrived → In service → Completed. SOS is available at any time.
- **Ops dashboard** (web, on Cloudflare Workers): approve providers, live map, SOS alarms, prices, disputes.
- **Backend** on Cloudflare (Workers + Durable Objects), with PostgreSQL + PostGIS reached through Hyperdrive.

These are **two separate store apps built from one codebase.** Keep both apps light and fast (§9).

---

## 2. Golden rules (do not break these)

1. **The server owns the job status.** Apps send *actions* (`accept`, `arrived`, `start`, `complete`, `cancel`) and only display whatever status the server sends. Never change the status on the device first.
2. **Accepting a job happens exactly once, and a provider holds one job at a time.** A job's status changes only inside that job's `JobRoom` Durable Object, and a provider is claimed only inside `ZoneIndex` (§6.5). A Durable Object **can** run other requests while one is awaiting `fetch`, Postgres or another object, so read and write the status in the object's own SQLite storage with **no `await` in between**. The first valid `accept` wins; every other provider gets `JOB_TAKEN`.
3. **Check roles on the server for every request.** Hiding a button in the app is not security. Provider actions require `role=provider` and `verified=true`, and require that provider to be the one assigned to the job.
4. **The Client app must never include provider-only code** (background tracking, navigation SDK, foreground service, full-screen alerts). Code shared by both apps lives in `packages/`.
5. **SOS must never be blocked.** The SOS endpoint does no expensive checks and has an SMS fallback. It logs the event in the `SosInbox` Durable Object before doing anything else, and **must work when Postgres is down** (§8).
6. **Keep secrets out of git.** Use `wrangler secret put` for the backend and `--dart-define-from-file` (git-ignored) for the apps.
7. **Every list endpoint returns pages, and every location payload is small** (`lat, lng, heading, speed, ts`).

---

## 3. Repository layout

```
breakdown/
├── AGENTS.md
├── apps/
│   ├── client/                 Flutter app: com.<company>.breakdown.client
│   └── provider/               Flutter app: com.<company>.breakdown.provider
├── packages/                   shared Dart packages (melos workspace)
│   ├── core/                   API client, auth, models, realtime socket, errors
│   ├── domain/                 job status machine, pricing, validation (pure Dart, no Flutter)
│   └── ui_kit/                 theme, components, l10n (ar + en, RTL), shared map widgets
├── backend/                    Cloudflare Worker (TypeScript)
│   ├── wrangler.jsonc
│   ├── src/
│   │   ├── index.ts            Hono router (REST + WebSocket upgrade)
│   │   ├── routes/             auth, me, jobs, providers, sos, share, admin, uploads
│   │   ├── durable/
│   │   │   ├── JobRoom.ts      one per job: status, offers, timers, sockets
│   │   │   ├── ZoneIndex.ts    one per city: live positions and job claims of providers
│   │   │   └── SosInbox.ts     one per city: SOS log, contact copies, alarms, share links
│   │   ├── db/                 SQL (postgres.js via Hyperdrive), migrations
│   │   ├── lib/                fcm.ts, sms.ts, routes-api.ts, auth.ts, geo.ts
│   │   └── types.ts
│   └── test/                   vitest 4 + @cloudflare/vitest-plugin
└── dashboard/                  ops web app (React + Vite), served as Worker static assets
```

Tooling: Flutter stable, Dart workspace via `melos`, Node LTS, `pnpm`, `wrangler` (latest).

---

## 4. Cloudflare resources

| Resource | Name | Status | Binding |
|---|---|---|---|
| Worker | `breakdown-api` | to create (`wrangler deploy`) | — |
| KV namespace | `breakdown-config` | **exists**, id `92600f299102482f89bb1018726f8571` | `CONFIG` |
| R2 bucket | `breakdown-media` | **blocked: R2 must first be enabled in the Cloudflare dashboard** | `MEDIA` |
| Durable Object | `JobRoom` | in code (SQLite-backed) | `JOB_ROOM` |
| Durable Object | `ZoneIndex` | in code (SQLite-backed) | `ZONE_INDEX` |
| Durable Object | `SosInbox` | in code (SQLite-backed) | `SOS_INBOX` |
| Hyperdrive | `breakdown-db` | to create after Postgres exists | `HYPERDRIVE` |
| Postgres + PostGIS | external (Neon or Supabase) | to create | via Hyperdrive |

Existing Worker in the account: `rigoo-marine-frontend` belongs to another project. **Do not modify it.**

`backend/wrangler.jsonc` starting point:

```jsonc
{
  "name": "breakdown-api",
  "main": "src/index.ts",
  "compatibility_date": "2026-12-01",
  "compatibility_flags": ["nodejs_compat"],
  "kv_namespaces": [{ "binding": "CONFIG", "id": "92600f299102482f89bb1018726f8571" }],
  "durable_objects": {
    "bindings": [
      { "name": "JOB_ROOM", "class_name": "JobRoom" },
      { "name": "ZONE_INDEX", "class_name": "ZoneIndex" },
      { "name": "SOS_INBOX", "class_name": "SosInbox" }
    ]
  },
  "migrations": [{ "tag": "v1", "new_sqlite_classes": ["JobRoom", "ZoneIndex", "SosInbox"] }],
  "observability": { "enabled": true }
}
```

Leave these two bindings out until the resources exist, or the deploy fails. Add each one once it has been created:

```jsonc
"r2_buckets": [{ "binding": "MEDIA", "bucket_name": "breakdown-media" }],   // after R2 is enabled and the bucket exists
"hyperdrive": [{ "binding": "HYPERDRIVE", "id": "<real id>" }]              // after Postgres and Hyperdrive exist
```

Secrets (`wrangler secret put`): `JWT_SECRET`, `FCM_SERVICE_ACCOUNT_JSON`, `GOOGLE_ROUTES_API_KEY`, `SMS_API_KEY`, `SMS_SENDER_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`.

Presigned upload URLs are signed with an R2 API token (the last two secrets) and also need the Cloudflare account ID as a plain var, `CF_ACCOUNT_ID`. The `MEDIA` binding alone cannot create them.

---

## 5. Job lifecycle

```
searching → offered → on_the_way → arrived → in_service → completed              (non-tow)
     ↑          │                                  in_service → in_transit → completed   (tow)
     └──────────┘ (decline / 20 s timeout → next provider)
Terminal: completed | cancelled_by_client | no_provider_found
cancelled_by_provider → back to searching (re-dispatch), only before the vehicle is loaded
sos_flag: can be set in ANY state (it is a flag, not a status)
```

| Action | Allowed from | Who | Extra checks |
|---|---|---|---|
| `create` | — | client | no other open job for this client |
| `accept` | `offered` (this provider holds an unexpired offer) | provider | claim in `ZoneIndex` succeeds (§6.5) |
| `decline` | `offered` | provider | — |
| `arrived` | `on_the_way` | assigned provider | provider within **200 m** of pickup |
| `start` | `arrived` | assigned provider | ≥1 "before" photo (MVP: optional) |
| `loaded` | `in_service` | assigned provider | tow jobs only; moves to `in_transit` |
| `complete` | `in_service` (non-tow), `in_transit` (tow) | assigned provider | final price ≥ 0 |
| `cancel` | any non-final status except `in_transit` | client or provider | client cancel is free while `searching` / `offered` |
| `sos` | any | client or provider | never rejected |

In `in_transit` the client's vehicle is on the truck, so neither side can cancel. They contact ops, who reassigns or closes the job through `/admin`.

Put this transition table in `packages/domain` (Dart) **and** `backend/src/durable/JobRoom.ts` (TS). Both copies must be covered by the same test cases.

---

## 6. Dispatch (inside `JobRoom` + `ZoneIndex`)

1. Online providers send their location to `ZoneIndex` (one Durable Object per city, e.g. `idFromName("doha")`). It keeps `{providerId, lat, lng, services[], truckType, status, jobId, suspended, ts, seenAt}` in its SQLite storage. The API updates `suspended` there whenever it changes in Postgres. `seenAt` is updated by every location post and heartbeat (§9). A provider not seen for **180 s** is marked offline, but keeps any job claim.
2. `JobRoom.create` asks `ZoneIndex` for candidates:
   - within 5 km (haversine), then 10 km, then 20 km if empty
   - `status=available`
   - offers the requested service
   - right truck type (flatbed required for EVs / AWD / when the client ticks "needs flatbed")
   - `seenAt` less than 150 s old (a parked truck's position is still valid)
   - not suspended for unpaid commission (§10)
3. Rank the top 10 by driving time using the **Google Routes API `computeRouteMatrix`**, with a field mask of only `originIndex,destinationIndex,duration,distanceMeters,condition`. Do not use the legacy Directions or Distance Matrix APIs.
4. Offer the job to the best match: send an FCM data message and schedule a **20 s** offer timer. On decline or timeout, offer it to the next provider. **SOS jobs:** offer to the top 3 at once; the first to accept wins.
5. On accept, in this order:
   1. `JobRoom` calls `ZoneIndex.claim(providerId, jobId)`. In one synchronous step, `ZoneIndex` moves the provider from `available` to `busy` for that job, or refuses.
   2. `JobRoom` then checks the job status and the offer and sets `on_the_way`, with no `await` in between (rule 2).
   3. If step 2 fails, call `ZoneIndex.release(providerId, jobId)` and return `JOB_TAKEN`.
   4. Notify the client and tell the other offered providers `JOB_TAKEN`.

   `claim` and `release` are safe to repeat. Release the claim whenever the job ends or the provider is removed from it.
6. If nobody accepts after **4 minutes** in total, set `no_provider_found`, alert ops, and show the hotline number in the app.
7. A Durable Object has **only one alarm**. `JobRoom` keeps a `timers` table (`kind`, `ref`, `due_at`) for the 20 s offers, the 4-minute limit and the 45 s ETA refresh. The alarm is always set to the earliest `due_at`; `alarm()` runs everything due, then sets the next one. Alarms can fire more than once, so each handler must be safe to repeat.
8. Write every offer to the `job_offers` table (for analytics) and every status change to `job_events`.

---

## 7. Realtime

- `GET /v1/jobs/:id/socket` upgrades to a WebSocket handled by that job's `JobRoom`. Use the **WebSocket Hibernation API** (`ctx.acceptWebSocket`) so idle rooms cost nothing.
- Server → client messages: `{"t":"status","s":"on_the_way","at":...}`, `{"t":"pos","lat":..,"lng":..,"h":..,"v":..,"ts":..}`, `{"t":"eta","sec":..}`, `{"t":"sos",...}`.
- The provider sends location by HTTP `POST /v1/providers/me/location` (a batch is allowed). While the provider is on a job, the server forwards positions to that job's room.
- The server recalculates the ETA every 45 s (Routes API), not on every location update.
- Only the client and the assigned provider may connect. The token goes in the `Authorization` header, never the URL. Every new connection is sent the current state, so clients just reconnect. The server closes the socket when the job is over or the provider is removed.
- Push notifications (FCM HTTP v1, sent from the Worker) carry status changes for when the app is in the background. They are sent in the user's `lang` and hold no names, plates or places. Every message has `data.type`: `job_offer` (`jobId`, `expiresAt` in ms; data only on Android), `offer_closed` (`jobId`) or `job_status` (`jobId`, `status`).

---

## 8. SOS

- `POST /v1/sos` with `{jobId?, lat, lng, kind: "button" | "request_flag"}`, handled in this order:
  1. Save the event in `SosInbox` storage.
  2. Push an alarm to the ops dashboard (its alarm socket is held by `SosInbox`).
  3. Send an SMS with a live-location link to the user's emergency contacts.
  4. If there is a job, set `sos_flag` on it, so the provider sees a red banner and the job is dispatched first.
  5. Copy the event to `sos_alerts` in Postgres, retrying until it succeeds.
- Steps 1–3 must not read or write Postgres. The API writes a copy of each user's first name and emergency contacts to `SosInbox` whenever they change.
- A failure in any one step must not stop the others.
- **Live-location link:** `GET /s/:token` is a public, read-only web page with a random, hard-to-guess token that expires after 24 h or when ops resolves the alert. It shows only the first name, the latest position and its time. While the alert is open, the app posts to `POST /v1/sos/:id/location`; the page must say when the position was last updated.
- App side:
  - The SOS button is held for 3 s to trigger.
  - Offer one-tap calling of the local emergency number (the user confirms the call).
  - If there's no internet, open a ready-to-send SMS with the coordinates.
- The app must state clearly: *this app does not replace police or ambulance services.*

---

## 9. Mobile rules

### Client app (`apps/client`)
- Packages allowed: google_maps_flutter, geolocator (foreground only), firebase_messaging, image_picker, http/dio (pick ONE), one state-management library (Riverpod).
- **Not allowed:** background location, foreground service, navigation SDK, full-screen intents.
- Direction of travel: ask the client which way they were heading (with an optional landmark). Do not try to infer it from GPS; the app is usually opened after the car has stopped.
- Location: request it only when needed. When targeting Android 17, use the new location button for the one-time "use my location" step.

### Provider app (`apps/provider`)
- Background tracking: Transistor `flutter_background_geolocation` (needs a paid licence for release builds), or a native module. Location update rate:

  | Provider state | Update rate |
  |---|---|
  | Offline | No tracking |
  | Online, waiting | Every 20 s or 50 m, plus a heartbeat every 60 s |
  | On a job | Every 4 s or 15 m, plus a heartbeat every 60 s |
  | Parked | GPS paused, heartbeat every 60 s with the last position |

  The heartbeat must keep running while the truck is still and the app is in the background. Test this on real Android and iOS devices.

  When the signal is weak, store points on the phone and send them in batches.
- **Android:**
  - Tracking runs as a `location` foreground service that starts on **Go online** and stops on **Go offline**.
  - Declare the foreground service type and background location in Play Console (with a demo video).
  - Job offers arrive as a high-priority FCM *data* message, shown as a heads-up notification with Accept/Decline and a loud sound on its own channel.
  - When the app is open, show the full in-app popup.
  - Onboarding links to "Manage full screen intents" and to the battery-optimisation exemption.
- **iOS:**
  - Job offers use `interruption-level: time-sensitive` plus Accept/Decline notification actions.
  - Use the `location` background mode. Show the "keep ringer on" tip.
- **Direction window:**
  - Map: truck, route line, client pin.
  - Bottom card: car details, issue, notes, photos, SOS banner.
  - Buttons: Call, Navigate (deep link to Google Maps / Waze), Arrived (enabled only within 200 m), Cancel with reason.

### Performance budgets (check in CI)
- Client Android download under 25 MB (App Bundle). Fail the build if size grows more than 10%.
- Cold start under 2 s on a mid-range Android phone. The map appears immediately using the last known location.
- Build releases with `--obfuscate --split-debug-info`. Use WebP images only, include only the font characters needed (ar + latin), and add no unused packages.
- Create the map once per session and reuse it. The client moves the truck marker smoothly between updates.
- Test on a low-end Android device every week.

### Languages
- Arabic + English from the first commit. Use `Directionality`-aware widgets and no hard-coded left/right padding.

---

## 10. Data model (Postgres + PostGIS)

```sql
users(id uuid pk, phone text unique, name text, lang text, roles text[], created_at timestamptz)
providers(user_id uuid pk ref users, services text[], truck_type text, truck_plate text, verified bool default false,
          suspended bool default false, rating numeric, created_at timestamptz)
provider_documents(id uuid pk, provider_id uuid, type text, r2_key text, status text, reviewed_by uuid)
vehicles(id uuid pk, client_id uuid, make text, model text, colour text, plate text, is_ev bool)
jobs(id uuid pk, client_id uuid, provider_id uuid null, vehicle_id uuid ref vehicles, service text, issues text[], notes text,
     photos text[], pickup geography(Point,4326), pickup_note text, travel_direction text,
     dropoff geography(Point,4326) null, status text, sos_flag bool default false,
     price_estimate int, final_price int, payment_method text,
     created_at, offered_at, accepted_at, arrived_at, started_at, loaded_at, completed_at, cancelled_at timestamptz,
     cancelled_by text, cancel_reason text)
job_offers(id bigserial pk, job_id uuid, provider_id uuid, wave int, sent_at timestamptz,
           response text check (response in ('accepted','declined','expired')), responded_at timestamptz)
job_events(id bigserial pk, job_id uuid, type text, actor uuid, location geography(Point,4326), created_at timestamptz)
location_pings(provider_id uuid, job_id uuid null, point geography(Point,4326), heading int, speed real,
               recorded_at timestamptz) partition by range (recorded_at)
sos_alerts(id uuid pk, job_id uuid null, raised_by uuid, location geography(Point,4326),
           status text check (status in ('open','acknowledged','resolved')), handled_by uuid, created_at timestamptz)
emergency_contacts(id uuid pk, user_id uuid, name text, phone text)   -- at most 5 per user
otp_codes(phone text pk, code_hash text, expires_at timestamptz, attempts int, sent_count int, window_start, last_sent_at)
payments(id uuid pk, job_id uuid unique, amount int, method text, confirmed_by uuid, confirmed_at timestamptz)
ratings(id uuid pk, job_id uuid, from_user uuid, to_user uuid, stars int check (stars between 1 and 5),
        comment text, created_at timestamptz, unique (job_id, from_user))
devices(id uuid pk, user_id uuid, app text check (app in ('client','provider')), platform text,
        fcm_token text unique, updated_at timestamptz)
commission_ledger(id bigserial pk, provider_id uuid, job_id uuid null, type text check (type in ('charge','settlement')),
        amount int, recorded_by uuid null, created_at timestamptz, unique (job_id, type))

-- backstop for rule 2: one active job per provider
create unique index one_active_job_per_provider on jobs (provider_id)
  where status in ('on_the_way','arrived','in_service','in_transit');
```

**Cash commission:** when a cash job completes, add a `charge` to `commission_ledger`. Providers pay it outside the app, and ops records a `settlement`. When a provider's unpaid balance passes the limit set in KV `CONFIG`, set `suspended` so they get no new offers (a job in progress is not affected).

Money is stored as integers in the smallest currency unit. All times are `timestamptz` in UTC.

---

## 11. API (v1, JSON, JWT bearer)

```
POST /v1/auth/otp/request      {phone}
POST /v1/auth/otp/verify       {phone, code} → {token, user}
GET  /v1/catalog               services, issues, prices (cached from KV CONFIG)
POST /v1/jobs                  create request → {job}
GET  /v1/jobs/:id              job snapshot
GET  /v1/jobs/current          the client's open job id (polled until push exists)
GET  /v1/providers/me/current  the provider's job, open offer or unpaid job from the last day, and whether online (polled until push exists)
POST /v1/jobs/:id/actions      {action: accept|decline|arrived|start|loaded|complete|cancel, ...}
POST /v1/jobs/:id/payment      assigned provider confirms cash received {amount}, once, after completion
POST /v1/jobs/:id/rating       {stars, comment?}  (client or assigned provider)
POST /v1/me/devices            {app, platform, fcmToken}  (on login and token refresh)
DELETE /v1/me/devices/:id      on logout
GET|POST /v1/me/vehicles       PATCH|DELETE /v1/me/vehicles/:id
GET|POST /v1/me/emergency-contacts   PATCH|DELETE /v1/me/emergency-contacts/:id
GET|PUT /v1/providers/me     provider profile; PUT applies (changes need approval again)
GET  /v1/providers/me/balance  commission owed and history (paged)
GET  /v1/jobs/:id/socket       WebSocket
POST /v1/providers/me/online   {online: bool}
POST /v1/providers/me/location [{lat,lng,h,v,ts}, ...]
POST /v1/uploads/sign          → presigned R2 PUT URL (docs, photos)
POST /v1/sos                   {jobId?, lat, lng, kind}
POST /v1/sos/:id/location      {lat, lng, ts}  (only the user who raised it)
GET  /s/:token                 public live-location page (no login)
GET  /v1/me/jobs               history (paged)
GET  /admin/providers?status=pending   (paged)
POST /admin/providers/:id/approval     {approved}
/admin/*                       ops dashboard API (role=ops), incl. reassign/close a job and record settlements
```

---

## 12. Milestones (do them in order and tick each one off)

### M0: Foundation
- [x] Monorepo, melos, lint rules, CI (format, analyze, test, size budget)
- [x] `backend/` with Hono, wrangler config above, vitest plugin, `/health`
- [ ] Postgres (Neon/Supabase) + PostGIS, migrations, Hyperdrive binding. *Migrations are written and tested on a local PostGIS (`DATABASE_URL=... pnpm db:migrate`). The hosted database and Hyperdrive are still to create.*
- [ ] **Blocked until the owner enables R2:** create bucket `breakdown-media`, add its binding and API token secrets (needed for M1 document upload)

### M1: Auth & profiles
- [ ] Phone OTP login, JWT, roles. *Built and tested, but no SMS provider is chosen: codes can only be printed locally (`SMS_DEV_LOG=true`).*
- [ ] Device token registration; vehicles and emergency contacts (with the `SosInbox` copy). *Done except the apps registering a push token, which needs a Firebase project.*
- [ ] Provider onboarding + document upload (R2 presigned) + admin approval. *Sign-up and approval work. Document upload waits for R2.*

### M2: Dispatch core
- [x] `ZoneIndex` (online/offline, positions, candidate query)
- [x] `JobRoom` (state machine, offers, 20 s alarms, accept that can only happen once, no-provider timeout). *Providers cannot learn of an offer until M3 adds push.*
- [x] Routes API ranking with field mask. *Tested against a fake; not yet against Google (needs `GOOGLE_ROUTES_API_KEY`). Without a key it ranks by straight-line distance.*
- [x] One-alarm timer scheduler; `claim` / `release` in `ZoneIndex`
- [x] Tests: two providers accepting at the same moment → exactly one wins; one provider accepting two jobs at once → gets exactly one; timeout → next provider; SOS → top 3 at once; parked provider with heartbeats still gets offers; offer and timeout timers fire (the ETA timer arrives with M3)

### M3: Realtime & notifications
- [x] WebSocket hibernation rooms, position forwarding, ETA every 45 s. *ETA is tested against a fake; it needs `GOOGLE_ROUTES_API_KEY`, and without one the client shows the straight-line distance.*
- [x] FCM HTTP v1 from the Worker (data messages for offers, notifications for status changes). *Tested against a fake and never sent to a real phone: it needs `FCM_SERVICE_ACCOUNT_JSON`, and the apps do not yet register or receive (needs Firebase, M4/M5).*

### M4: Client app
- [ ] Home map, service/issue picker, car picker, confirm, searching, live tracking, pay (cash), rate, history. *Everything except the map is built: pickers, request, searching, status tracking, cash (confirmed by the provider), rating from both apps, and history. A tow destination is optional free text until there is a map to pick it on.*
- [ ] Arabic + English, RTL. *Done for the screens that exist.*

### M5: Provider app
- [ ] Onboarding, online toggle + foreground service, job popup (Android + iOS rules), direction window, job steps, earnings (basic). *Onboarding, online toggle, offer screen, direction window and job steps work only while the app is open. No foreground service, push popup, map or earnings.*

### M6: SOS + ops dashboard
- [ ] SOS endpoint, contact SMS, live-location page, offline SMS fallback, banners in both apps
- [ ] Test: with Postgres unreachable, SOS still logs, alarms ops and texts contacts
- [ ] Dashboard: live map, jobs list, SOS alarms, provider approval, prices (writes to KV), commission balances and settlements

### M7: Hardening
- [ ] Load test (500 online providers, 50 jobs/min); battery test on the provider app (1 h online)
- [ ] Detect fake GPS (mock locations) on the provider app; rate limits; logs and alerts
- [ ] Store submission: demo accounts for both apps, Play Console declarations, privacy labels

---

## 13. Definition of done (every task)

- Tests are added or updated and pass (`pnpm test` in backend, `melos run test` for Dart).
- No new package in the Client app without a written reason in the PR.
- Both apps still meet the size and startup budgets.
- All user-facing text exists in both `ar` and `en`.
- Tick off the milestone checkbox in this file.

## 14. Open decisions (ask the owner; meanwhile use the defaults)

| Decision | Default |
|---|---|
| Launch city | Single city, `ZoneIndex` name `"doha"` (configurable) |
| Providers | Independent drivers first, fleet accounts in phase 2 |
| SOS | Ops team + emergency contacts + one-tap emergency call |
| Pricing | Fixed price per service + per-km for towing, stored in KV `CONFIG` |
| Payment | Cash at launch |
| Commission rate and unpaid limit | **Owner must set both before launch.** Keep them in KV `CONFIG`; use 0% and no limit in development |
