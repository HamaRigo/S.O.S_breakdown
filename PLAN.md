# Work plan: what's done and what's left

**Last updated:** 21 December 2026

Start here when you come back. Full specifications are in [`AGENTS.md`](AGENTS.md); this file tracks progress and next steps.

`[x]` done · `[ ]` to do · 🟢 can start now · 🔒 waiting on something

---

## Where we are

| Milestone | State |
|---|---|
| M0 Foundation | Code done. Hosted database and R2 still missing |
| M1 Login and profiles | Mostly done |
| M2 Dispatch | Built and tested locally |
| M4 Client app | Done except the map |
| M5 Provider app | Main screens work while the app is open |
| M3 Realtime and push | Built and tested locally; push never sent to a real phone |
| M6 | Backend for SOS, commission and position history written, **not tested yet**. Apps' SOS screens and dashboard not started |
| M7 | Not started |

---

## Do first when you resume

- [x] Commit and push the M1 work to `master`
- [x] Size baselines raised to about 7.9 MB after the M1 login screens (client limit is 25 MB)
- [ ] **Run the tests** once Docker is unpaused: start the database (README), `db:migrate`, then `npx vitest run` in `backend/`. The 18 Dec work has never been run. What to run and cover is listed in [`TEST_REQUIREMENTS.md`](TEST_REQUIREMENTS.md)
- [ ] Optional cleanup: `git rm -r --cached .idea backend/worker-configuration.d.ts` (tracked by mistake, now ignored)

---

## Done

### Planning
- [x] Plan reviewed and updated to version 2
- [x] `AGENTS.md` fixed (double-accept, parked providers, timers, SOS, towing, commission)
- [x] `README.md` with diagrams

### M0: Foundation
- [x] Two Flutter apps and the `core`, `domain` and `ui_kit` packages
- [x] Backend skeleton with `/health` and three Durable Objects
- [x] Database migrations, tested on a local PostGIS
- [x] CI: format, analyze, tests, size check (passed on both pushes)

### M1: Login and profiles
- [x] Phone and one-time-code login, both apps
- [x] Client: cars and emergency contacts
- [x] Provider: sign-up and approval status
- [x] Backend endpoints, including ops approval and device tokens
- [x] Flutter tests, 11 backend tests, and a client-to-backend run

---

## To do by you

### Accounts and services

| | Task | Unblocks |
|---|---|---|
| [ ] | Enable R2, create bucket `breakdown-media` and an API token | Provider document upload |
| [ ] | Create a Postgres database on Neon or Supabase | Deploying the backend |
| [ ] | Choose an SMS provider | Real logins and SOS texts |
| [ ] | Create a Firebase project | Push notifications and job offers |
| [ ] | Get a Google Maps Platform key (with billing) | Maps and arrival times |
| [ ] | Install Android Studio and Flutter 3.50.3 | Running the apps on your Mac |
| [ ] | Install Xcode | iPhone builds |
| [ ] | Apple Developer account | App Store release |
| [ ] | Google Play developer account | Play Store release |
| [ ] | Licence for the background location plugin | Provider app release builds |

Never paste keys or tokens into a chat or commit them. Use `wrangler secret put`.

### Decisions

- [ ] **Launch country and city** (decide this first: it affects SMS, payments, emergency number and data laws)
- [ ] Company ID to replace `com.example` (cannot change after the first store upload)
- [ ] Commission rate and unpaid limit
- [ ] Who answers SOS alarms, including at night
- [ ] Who builds the web dashboard
- [ ] Where ID documents may legally be stored

---

## To do in code

### Finish M0 and M1
- [ ] 🔒 Hyperdrive binding and first deploy (needs the database)
- [ ] 🔒 R2 binding, secrets and provider document upload (needs R2)
- [ ] 🔒 Send real SMS codes (needs an SMS provider)
- [ ] 🔒 Apps register push tokens (needs Firebase)
- [ ] 🟢 Try the screens on a phone or emulator (needs Android Studio on your Mac)

### M2: Dispatch core
- [x] `ZoneIndex`: online/offline, positions, candidate search
- [x] `JobRoom`: status changes, offers, 20 s timer, 4-minute limit, job endpoints
- [x] One-alarm timer scheduler, and `claim` / `release` of providers
- [x] Tests for double accept, timeouts, SOS and parked providers
- [ ] One test failed once in about 45 runs (`lets only the people on the job see it or act on it`). Cause unknown; its checks are now more detailed
- [x] Driving-time ranking, tested against a fake (🔒 real calls need the Maps key)

### M3: Realtime and notifications
- [x] Live connection per job, position forwarding, both apps updated to use it
- [x] Arrival time every 45 s, tested against a fake (🔒 real values need the Maps key)
- [x] Server side of push, tested against a fake
- [ ] 🔒 Apps receive push, and a real delivery test (needs Firebase)
- [ ] Position history to `location_pings` written 18 Dec (only while on a job, never fails the post), **untested**

### M4: Client app
- [x] Service picker, car picker, request, searching, status tracking, call and cancel (Stitch design style)
- [ ] 🔒 Home map and live tracking (needs the Maps key; a placeholder stands in)
- [x] History, cash confirmation (by the provider) and rating from both sides
- [ ] 🔒 Currency symbol on amounts (decide the launch country)
- [ ] 🔒 Choose the tow destination on the map (now optional text)

### M5: Provider app
- [ ] 🔒 Going online with background tracking (test on real phones)
- [ ] 🔒 Job popup with push and sound (needs Firebase); the in-app offer screen is built
- [x] Online switch, offer with countdown, direction window and job steps (app must stay open)
- [ ] 🟢 Earnings and the provider's job history
- [x] Tell the provider when the client cancels

### M6: SOS and ops dashboard
- [ ] SOS backend written 18 Dec (`SosInbox`, `/v1/sos`, `/s/:token`, ops endpoints) and typechecks, **tests not run yet** (start the local database, then `vitest run test/sos.test.ts`). Still to do: the apps' SOS screens (hold 3 s, banner, offline SMS), which need Flutter installed
- [ ] 🔒 Contact texts (needs an SMS provider)
- [ ] 🟢 Dashboard: live map, jobs, approvals, prices, commission
- [ ] Commission written 18 Dec, **untested**: charge on completion (`lib/commission.ts`, rate and limit in KV `CONFIG` key `commission` as `{rateBp, limit}`), auto-suspend and removal from `ZoneIndex`, `POST /admin/providers/:id/settlements`, `GET /v1/providers/me/balance`

### M7: Hardening and release
- [ ] Load and battery tests, fake-GPS detection, rate limits, logs and alerts
- [ ] Privacy policy, terms and in-app account deletion
- [ ] Store submission with demo accounts and declarations

---

## Deadline to remember

**27 January 2027:** Google Play's precise-location rule applies. Apps that request precise location need a declaration in Play Console, and apps targeting Android 17 must use the location button for one-time requests. Recheck the [policy guide](https://support.google.com/googleplay/android-developer/answer/17033915) before submitting.

---

## How to continue

Tell the coding agent one of these:

- `start M6 from PLAN.md`
- `R2 is enabled, add document upload`
- `the database is ready, deploy the backend`

When a task is finished, tick it here and in `AGENTS.md`.
