# Roadside Assistance App: Product & Technical Plan

*Version 2. December 2026. Build instructions for coding agents are in `AGENTS.md`.*

An on-demand roadside assistance platform, similar to Uber but for car breakdowns. A client asks for the nearest **active** tow truck or service provider. The provider accepts the job from a popup. Both sides then follow the job live through to completion. SOS is available at every step.

---

## 1. Products

| Product | Platform | Purpose |
|---|---|---|
| **Client app** | iOS + Android | Request help, track the provider live, pay, rate, SOS |
| **Provider app** | iOS + Android | Go online, receive and accept jobs, navigate, complete jobs, earnings, SOS |
| **Ops dashboard** | Web | Approve providers, live map, SOS alarms, pricing, disputes, reports |

**Decision:** two separate store apps built from **one shared codebase**. Both apps are kept light and fast.

Why two apps instead of one app with a role switch:
- Only the Provider app asks for heavy permissions (background location, loud full-screen job alerts). This makes store reviews much easier.
- The Client app stays small because the background tracking and navigation code isn't in it.
- Store ratings stay separate, so provider complaints about payouts don't show up on the page clients see.
- Each app can be released on its own schedule.

Role management still exists **on the server** (client, provider, ops admin, and later fleet owner).

---

## 2. Job lifecycle

| Status | Triggered by | Client sees | Provider sees |
|---|---|---|---|
| `searching` | Client confirms request | "Finding nearest provider" (free cancel) | — |
| `offered` | Server | Still searching | Job popup, 20 s countdown, Accept / Decline |
| `on_the_way` | Provider accepts | Truck moving on map, ETA, driver, plate | Direction window: route, client pin, issue |
| `arrived` | Provider taps Arrived (GPS-checked, ~200 m) | Arrival alert | Start service |
| `in_service` | Provider starts work | Live job timeline | Work in progress (photos before work) |
| `in_transit` | Towing only: provider taps Loaded | Vehicle on the way to drop-off | Drive to drop-off |
| `completed` | Provider completes | Pay + rate | Collect payment + rate client |

Exit states:
- `cancelled_by_client`
- `cancelled_by_provider`: the job goes back to `searching` automatically (only before the vehicle is loaded)
- `no_provider_found`: no one accepted within 4 minutes; ops is alerted and the client sees a hotline number

**SOS** is a flag that can be raised at **any** status. It is not a step in the sequence.

Once the vehicle is loaded (`in_transit`), neither side can cancel. They contact ops, who reassigns or closes the job.

Rule: **the server owns the status.** The apps only send actions (accept, arrived, complete) and show whatever status the server says. A job can be accepted only once, and a provider holds one active job at a time.

---

## 3. Client app

**Request flow**
1. The map opens on the last known location. For a fresh precise position the client uses Android's location button where required (§8). They can drag the pin, add a landmark (e.g. "after Exit 12, heading north") and say which way they were heading, so on a divided highway the provider knows which side of the road to go to.
2. Service: Tow, Battery jump, Flat tyre, Fuel delivery, Lockout, Mechanic.
3. Issue buttons (won't start, overheating, accident…), plus an optional photo or note.
4. Choose a saved car (make, model, colour, plate). For towing, also choose a drop-off point.
5. Price estimate → Confirm → Searching screen.
6. Tracking: provider card (name, photo, plate, rating), the truck moving live, ETA, Call, SOS.
7. Arrived → In service → (towing: on the way to drop-off) → Completed → Pay cash → Rate.

**Screens:** Splash/Login (phone number + one-time code) · Home map · Service & issue picker · Car picker · Confirm & price · Searching · Live tracking · Payment · Rating · History · Profile & cars · Emergency contacts · Settings/language.

---

## 4. Provider app

**Flow**
1. Sign up and upload ID, driving licence, truck registration, insurance and truck photos. The ops team approves.
2. **Go online** toggle starts location sharing.
3. **Job popup** (loud sound, 20 s countdown) shows: service, issue, distance, ETA, payout, and a red SOS badge if the client raised one. Accept / Decline.
4. **Direction window** (after Accept):
   - Map: the provider's truck, the route, the client's pin, ETA and distance.
   - Bottom card: client name, car (make/model/colour/plate), selected issue, notes, photos, SOS banner.
   - Buttons: Call · Navigate (opens Google Maps / Waze) · Arrived (enabled only within ~200 m) · Cancel with reason.
5. Start service → (towing: Loaded → drive to drop-off) → Complete (photos, final price) → Confirm cash received → Rate client.

**Screens:** Login · Onboarding & documents · Pending approval · Home (online/offline) · Job popup · Direction window · Job steps · Earnings · History · Profile & truck · Settings (battery/alert setup help).

---

## 5. Dispatch: finding the nearest active provider

1. Online providers send their location (adaptive rate, see §10) and a heartbeat every 60 s, even when parked. Live positions are kept in a **Durable Object per city** (`ZoneIndex`).
2. **Shortlist** providers within 5 km who:
   - offer the requested service
   - have the right truck type (many EVs and all-wheel-drive cars should only be carried on a flatbed)
   - are available (not busy)
   - have been heard from in the last 150 s
   - are not suspended for unpaid commission

   If nobody matches, widen to 10 km, then 20 km. A provider not heard from for 180 s is marked offline.
3. **Rank** the top 10 by real driving time using the **Google Routes API** (Compute Route Matrix), not straight-line distance. Request only the fields you need, which cuts both response time and cost. Note: the older Directions and Distance Matrix APIs can't be enabled in new Google Cloud projects.
4. **Offer** the job to the best match for 20 s. If they decline or don't answer, offer it to the next one. For SOS jobs, offer it to the top 3 at once; the first to accept gets it.
5. **Accepting must be all-or-nothing, in both directions.** Each job has its own Durable Object (`JobRoom`), so two providers can never win the same job; the others see "Job taken". `ZoneIndex` claims the provider before the job is assigned, so one provider can never win two jobs. A unique index in Postgres backs this up.
6. The provider stays `busy` until the job ends.
7. If no one accepts in 4 minutes, set `no_provider_found`, alert ops, and show the client a hotline number.

---

## 6. Keeping both screens in sync

- Each active job gets its own live connection (**WebSocket**, handled by the job's Durable Object). It carries status changes and the provider's position, and is open only during the job.
- **Push notifications** (FCM) cover job offers and key status changes when the app is in the background or closed. Each phone registers its push token with the server.
- On the client, the truck marker moves smoothly between position updates.
- The server recalculates the ETA every 45 s, not on every location update.
- Every status change is saved with a timestamp, along with the provider's GPS trail. These are needed for disputes, payouts and SOS investigations.

---

## 7. SOS

**A. Emergency request flag.** The client marks the request as "accident", "injured" or "unsafe location":
- The job is dispatched first (offered to the top 3 at once).
- A red SOS badge appears on the provider's popup and direction window.
- An alarm sounds on the ops dashboard.

**B. SOS button.** Available on every job screen in **both** apps, because providers can be in danger too. Hold for 3 s to trigger:
- Saves the event with time and location.
- Alerts the ops team with the user's live location.
- Texts a live-location link to the user's saved emergency contacts.
- Offers one-tap calling of the local emergency number. The phone asks the user to confirm before dialling.
- If there's no internet connection, opens a ready-to-send SMS with the coordinates.

**SOS must not depend on the main database.** Alerts are logged first in their own Durable Object (`SosInbox`), which also keeps a copy of emergency contacts, and are copied to Postgres afterwards.

**Live-location page.** The link in the text opens a public, read-only web page. It shows the first name, latest position and its time, and expires after 24 h or when ops resolves the alert.

The app must state clearly that it does **not** replace police or ambulance services.

---

## 8. Phone platform rules

**Android: job popup**
- From Android 14, the full-screen "incoming call" style popup is reserved for calling and alarm apps. Apps installed from Google Play lose this permission by default.
- Use a high-priority push that shows a heads-up notification with Accept/Decline buttons and a loud custom sound. Show the full popup inside the app when it's already open.
- During provider onboarding, offer a shortcut to Android's "Manage full screen intents" setting so providers can turn it on themselves.

**Android: provider tracking**
- Run tracking as a **location foreground service**. Android shows a permanent notification while it runs.
- The service must start from a user action (**Go online**) and stop when the task ends (**Go offline**).
- Declare the foreground service type in Play Console.
- Providers keep driving with the app minimised, so expect Google's **background-location declaration and review** (with a demo video). Without approval, updates can be blocked.

**Android: new precise-location rule**
- Once an app targets Android 17, one-time location use (such as the client's request step) must use Android's new **location button**.
- Continuous precise location (the provider app) must be justified in a Play Console declaration. The declaration is available from December 2026 and required from **27 January 2027**.

**iOS: job popup**
- iOS apps can't appear on top of other apps, so job offers arrive as **Time Sensitive** notifications. These break through Focus modes, but the silent switch still mutes them.
- "Critical" alerts need special approval from Apple and are rarely granted.
- Tell providers to keep the ringer on. When the app is open, play the alert sound inside the app.

**iOS: provider tracking**
- Use the `location` background mode.

**Android battery savers**
- Some phone brands close background apps aggressively. Add an onboarding step that shows providers how to exclude the app from battery saving.
- The app sends a heartbeat every 60 s, even when parked. The server marks a provider offline after 180 s without one. Test this on real devices.

**Store review**
- Give Apple and Google working demo accounts for both apps.

---

## 9. Codebase structure

```
breakdown/
├── AGENTS.md
├── apps/
│   ├── client/      client screens, own app ID, icon, store listing
│   └── provider/    provider screens, own app ID, icon, store listing
├── packages/
│   ├── core/        login, API client, data models, live connection, errors
│   ├── domain/      job statuses, pricing, validation (no UI code)
│   └── ui_kit/      theme, components, Arabic/English text (RTL), shared map widgets
├── backend/         Cloudflare Worker + Durable Objects
└── dashboard/       ops web app
```

- About 60–70% of the code is shared.
- One automated build pipeline produces both apps. Each app has its own version number.
**Which app includes what**

| Feature | Client | Provider |
|---|---|---|
| Google Maps view | ✓ | ✓ |
| Location while the app is open | ✓ | ✓ |
| Background tracking plugin | ✗ | ✓ |
| Foreground service + battery-saver setup | ✗ | ✓ |
| Loud job alert (full-screen / Time Sensitive) | ✗ | ✓ |
| Turn-by-turn navigation | ✗ | Phase 2 (MVP: open Google Maps / Waze) |
| Document upload, earnings | ✗ | ✓ |
| Payments, ratings, SOS | ✓ | ✓ |

---

## 10. Keeping the apps light and fast

**App size**
- Android: publish as an App Bundle so each phone downloads only the code for its own chip and screen. Build releases with `--obfuscate --split-debug-info`.
- Every new package needs a clear reason. Use one HTTP library and one state-management approach, and avoid heavy UI or animation kits.
- Use WebP images, include only the icons you use, and include only the font characters you need (Arabic + Latin). Load documents and photos from the network.
- Set a size limit in the build pipeline, e.g. Client app download under ~25 MB on Android. Fail the build if size grows more than 10%.

**Startup**
- Open straight onto the map using the last known location. Fetch a fresh GPS fix in the background.
- Start analytics and other non-essential services after the first screen appears.
- Cache the lists of services and issues on the phone and refresh them quietly.
- Target: cold start under ~2 s on a mid-range Android phone.

**Map**
- Create the map once per session and reuse it.
- Show only the markers needed: client pin, truck, route line.
- Move the truck marker smoothly instead of requesting more frequent updates.

**Network**
- Open the live connection only during an active job. The rest of the time, use plain requests plus push notifications.
- Keep location messages tiny: `lat, lng, heading, speed, ts`.
- Compress responses and cache data that rarely changes.

**Provider battery: location update rate**

| Provider state | Update rate |
|---|---|
| Offline | No tracking |
| Online, waiting | Every 20 s or 50 m, plus a heartbeat every 60 s |
| On a job | Every 4 s or 15 m, plus a heartbeat every 60 s |
| Parked | GPS paused, heartbeat every 60 s with the last position |

When the signal is weak, store points on the phone and send them in batches.

**Testing:** test on a low-end Android phone every week.

---

## 11. Tech stack

| Layer | Choice |
|---|---|
| Mobile | Flutter (2 apps, 1 codebase), Riverpod |
| Background tracking | Transistor Software background-geolocation plugin (paid licence needed for release builds) or your own native code |
| Backend | Cloudflare Workers (TypeScript) + Durable Objects (job rooms, live positions, SOS, timers) |
| Database | PostgreSQL + PostGIS (Neon or Supabase), reached through Hyperdrive |
| Files and config | R2 (photos, documents; must be enabled first) + KV (catalog, prices, limits) |
| Maps & ETA | Google Maps SDK + Routes API |
| Navigation | MVP: open Google Maps / Waze. Later: Google Navigation SDK (official Flutter plugin; billed per destination, first 1,000/month free) |
| Push | Firebase Cloud Messaging (Android + iOS via APNs) |
| SMS | Login codes + SOS texts |
| Ops dashboard | React + Vite, served by Cloudflare Workers, with live map |
| Payments | Cash at launch, then cards via a local payment gateway |
| Hosting | Cloudflare |

---

## 12. Data model (main tables)

- `users`: id, phone, name, language, roles
- `providers`: user_id, services[], truck_type, truck_plate, rating, verified, suspended (live status and position are in `ZoneIndex`)
- `provider_documents`: provider_id, type, file, status
- `vehicles`: client_id, make, model, colour, plate
- `jobs`: client_id, provider_id, vehicle_id, service, issues[], notes, photos[], pickup (point), travel_direction, dropoff (point), status, sos_flag, price_estimate, final_price, payment_method, one timestamp per status, cancellation reason
- `job_offers`: job_id, provider_id, wave, sent_at, response (accepted/declined/expired), responded_at
- `job_events`: job_id, type, actor, location, created_at
- `location_pings`: provider_id, job_id, point, heading, speed, recorded_at (split into partitions by day)
- `sos_alerts`: job_id, raised_by, location, status (open/acknowledged/resolved), handled_by
- `devices`: user_id, app, platform, push token
- `commission_ledger`: provider_id, job_id, type (charge/settlement), amount
- `emergency_contacts`, `payments`, `ratings`

**Cash commission:** each completed cash job adds a charge. Providers pay outside the app and ops records the settlement. Above an unpaid limit, a provider gets no new offers.

---

## 13. Phases

**MVP (~3–4 months; team: 2 mobile developers, 1 backend developer, 1 designer, part-time QA/PM)**
- Login with phone number and one-time code
- Provider onboarding with manual approval
- Online/offline toggle
- Requests with the issue picker
- Dispatch + job popup
- All statuses + live tracking
- Direction window + Navigate button
- Calling between client and provider
- SOS (A + B)
- Fixed prices, cash payment, ratings
- Commission tracking and settlements for cash jobs
- Live-location page for SOS
- Ops dashboard
- Arabic + English from day one, if the market needs it

**Phase 2**
- Card payments and provider payouts
- In-app chat with hidden phone numbers
- In-app turn-by-turn navigation
- Booking for later
- Fleet accounts (one tow company, many trucks)
- Quotes for complex jobs

**Phase 3**
- Insurers and rental/leasing companies as business clients (API + monthly invoicing)
- Memberships
- Prices that change with demand

**Launch tip:** sign up providers before clients. Partner with existing tow companies in one city first.

---

## 14. Open decisions

1. **Launch city/country:** affects languages, payment gateway, emergency number and towing licence rules.
2. **Providers:** independent drivers, fleets, or both? *(Default: independent drivers first, fleets in Phase 2.)*
3. **SOS scope:** connect to a 24/7 ops team and emergency services, or only mark the job as urgent? *(Default: full version, §7.)*
4. **Pricing:** fixed list, provider quotes, or both? *(Default: fixed price per service + per-km for towing.)*
5. **Team skills:** Dart or JavaScript? *(Default: Flutter.)*
6. **Commission rate and unpaid limit:** must be set before launch. *(No default.)*
