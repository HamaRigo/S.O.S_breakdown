# Test requirements

What has to be in place to run each kind of test, and what each test must cover. `[ ]` not done · `[x]` done.

---

## 1. Environment (needed before anything runs)

| | Requirement | How |
|---|---|---|
| [ ] | Docker Desktop running (not paused) | Whale menu → Resume |
| [ ] | Local PostGIS | `docker run -d --name breakdown-pg --platform linux/amd64 -e POSTGRES_PASSWORD=local -p 127.0.0.1:5432:5432 postgis/postgis:17-3.5` (README line 271) |
| [ ] | Migrations applied | `cd backend && DATABASE_URL=postgres://postgres:local@127.0.0.1:5432/postgres corepack pnpm db:migrate` |
| [ ] | Backend dependencies | `cd backend && corepack pnpm install` (`pnpm` is not on the PATH, use `corepack pnpm`) |
| [ ] | Flutter 3.50.3 + Dart | Not installed. Needed for every app and package test |
| [ ] | Android Studio / Xcode | Emulators and real-device tests |
| [ ] | Real Android and iOS phones | Background tracking, heartbeat, push, SOS hold |
| [ ] | Low-end Android phone | Cold-start and size budgets |

Run: `cd backend && npx vitest run` (all) or `npx vitest run test/sos.test.ts` (one file). Type check: `npx tsc --noEmit`.

---

## 2. Backend tests that exist but have never been run (written 18 Dec)

`backend/test/sos.test.ts` (13 tests). Each must pass:

- [ ] SOS is logged, contacts are texted, a copy reaches `sos_alerts`
- [ ] Two taps at once make one alert, and contacts are texted once
- [ ] A user with no contacts still raises the alarm
- [ ] No token → 401. Bad coordinates or kind → 400. A bad `jobId` is ignored, not rejected
- [ ] **Postgres unreachable:** SOS still logs, alarms ops and texts contacts; the copy lands once Postgres is back
- [ ] A job is flagged for the client or the assigned provider only; a stranger's alert is not attached to the job
- [ ] A finished job is not flagged
- [ ] Share page shows first name and position only, with `no-store` and `noindex`
- [ ] Share page escapes the name and returns 404 for guessed or malformed tokens
- [ ] Location posts update the page, older ones are ignored, only the owner may post
- [ ] Resolving ends the link (410, no position) and stops location posts (409)
- [ ] Link expires after 24 h
- [ ] Ops: list, acknowledge, resolve, repeat safely, reject invalid moves (409), non-ops get 403

Known weak spots in this file to fix on first run:
- [ ] The job-flag test waits a fixed second for the Postgres copy. Replace it with polling
- [ ] The Postgres-down test assumes changing `bindings.DATABASE_URL` reaches the Worker. If `GET /v1/me` does not fail, find another way to break the connection

## 3. Backend tests still to write

**Commission** (`test/commission.test.ts`)
- [ ] Completing a cash job adds one charge; repeating the sync adds no second charge
- [ ] Charge equals `round(finalPrice × rateBp / 10000)`; with no KV setting it is 0
- [ ] Balance over the limit sets `suspended` and removes the provider from `ZoneIndex`; they get no new offers
- [ ] A job already in progress is not affected by suspension
- [ ] A settlement lowers the balance; going back under the limit lifts the suspension
- [ ] Settlement rejects amount ≤ 0 or non-integer, unknown provider (404), non-ops (403)
- [ ] `GET /v1/providers/me/balance` is paged and provider-only

**Location history** (`test/pings.test.ts`)
- [ ] Positions are saved only while the provider is on a job
- [ ] Invalid points are skipped; timestamps outside the last 24 h or more than 60 s ahead become "now"
- [ ] A database failure does not fail the location post
- [ ] Batch of 100 is one insert

**SOS extras**
- [ ] Ops socket receives `raised` and `updated` events and a snapshot on connect
- [ ] Non-ops cannot open `/admin/sos/socket`
- [ ] Retry backoff: repeated failures raise the delay (5 s → 5 min cap)
- [ ] Alert raised on a `searching` job → later dispatch round offers to 3 providers
- [ ] Purge removes only resolved, fully copied alerts older than 30 days

**Existing area to recheck**
- [ ] The flaky test: `lets only the people on the job see it or act on it` (failed once in about 45 runs). Run it 100 times in a loop

---

## 4. Rules from `AGENTS.md` that need a test

- [ ] Transition table has the same test cases in Dart (`packages/domain`) and TypeScript (`transitions.test.ts`)
- [ ] Two providers accept at once → exactly one wins; one provider accepts two jobs → gets one (M2, built)
- [ ] Every provider action checks `role=provider`, `verified`, and assignment
- [ ] Every list endpoint is paged; location payloads stay small
- [ ] Arrived is refused beyond 200 m of pickup
- [ ] No cancel in `in_transit`

---

## 5. Flutter tests (blocked until Flutter is installed)

- [ ] `melos run test` passes for `core`, `domain`, `ui_kit` and both apps
- [ ] Arabic and English for every string; RTL layout checked on each screen
- [ ] **SOS screen (not built yet):** hold for 3 s to trigger; a shorter hold does nothing
- [ ] SOS with no internet opens a ready SMS with coordinates
- [ ] SOS screen says the app does not replace police or ambulance services
- [ ] Client app contains no provider-only code (background location, navigation SDK, foreground service, full-screen intents)

---

## 6. Device tests (real phones, M5 and M7)

- [ ] Android foreground service starts on Go online and stops on Go offline
- [ ] Heartbeat every 60 s keeps running with the truck still and the app in the background (Android and iOS)
- [ ] Weak signal: points are stored and sent in a batch
- [ ] Job offer push: heads-up with Accept/Decline on Android; time-sensitive on iOS
- [ ] Battery: 1 hour online
- [ ] Fake GPS (mock location) is detected

---

## 7. Performance and release gates

- [ ] Client Android bundle under 25 MB; build fails on more than 10% growth
- [ ] Cold start under 2 s on a mid-range Android phone
- [ ] Load test: 500 online providers, 50 jobs per minute
- [ ] Release build with `--obfuscate --split-debug-info`

---

## 8. Needs an outside account first

| Test | Waiting on |
|---|---|
| Real SMS codes and SOS contact texts | SMS provider |
| Real push delivery | Firebase project |
| Real arrival times (Routes API) | Google Maps key |
| Document upload | R2 enabled |
| Deploy and Hyperdrive check | Hosted Postgres |
| SOS texts with the real link host | `PUBLIC_URL` set after first deploy |
