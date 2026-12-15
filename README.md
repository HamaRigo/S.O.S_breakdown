# Breakdown: Roadside Assistance Platform

An on-demand roadside assistance platform, similar to a ride-hailing app but for car breakdowns. A client asks for help, the nearest available provider accepts, and both follow the job live until it's done. SOS is available on every job screen.

> **Status: first job screens.** A client can request help and follow the job, and an approved provider can go online, accept and complete it. Job updates and the provider's position arrive over a live connection while the app is open. Push notifications are built on the server but the apps cannot receive them yet. Maps and SOS alerts are **designed but not built**; the SOS button only offers to call emergency services.

- Product and technical plan: [`Roadside-Assistance-App-Plan (1).md`](<Roadside-Assistance-App-Plan (1).md>)
- Build instructions and full specification: [`AGENTS.md`](AGENTS.md)
- Progress and next tasks: [`PLAN.md`](PLAN.md)

---

## Contents

- [What exists today](#what-exists-today)
- [Products](#products)
- [Architecture](#architecture)
- [Job lifecycle](#job-lifecycle)
- [Dispatch](#dispatch)
- [SOS](#sos)
- [Data model](#data-model)
- [Repository layout](#repository-layout)
- [Getting started](#getting-started)
- [Continuous integration](#continuous-integration)
- [Roadmap](#roadmap)
- [Open decisions](#open-decisions)

---

## What exists today

| Area | Built | Still to do |
|---|---|---|
| Client app | Login, cars, contacts, requests, live job status, rating, history, Arabic and English | Map, SOS alerts |
| Provider app | Login, sign-up, going online, offers, job steps, cash confirmation, rating | Documents, background tracking, push, earnings, SOS alerts |
| `domain` package | Job statuses and transition rules | Pricing, validation |
| `core` package | API client, login, models, live connection | |
| `ui_kit` package | Theme, translations, login, shared job widgets | Map widgets |
| Backend | Login, profile, vehicles, contacts, device tokens, provider approval, jobs and dispatch, live updates, push sending, payments, ratings, history | SOS |
| Database | Migrations | Hosted Postgres and Hyperdrive |
| SMS | Printed to the log in development | Choose a provider |
| File storage | Nothing | R2 must be enabled first |
| Ops dashboard | Nothing | Planned for M6 |

---

## Products

| Product | Platform | Purpose |
|---|---|---|
| **Client app** | iOS + Android | Request help, track the provider, pay, rate, SOS |
| **Provider app** | iOS + Android | Go online, accept jobs, navigate, complete jobs, earnings, SOS |
| **Ops dashboard** | Web | Approve providers, live map, SOS alarms, prices, disputes |

The two apps are separate store listings built from one codebase, so the client app never carries background tracking or other provider-only code.

---

## Architecture

```mermaid
flowchart LR
    subgraph Apps
        C[Client app<br/>Flutter]
        P[Provider app<br/>Flutter]
        O[Ops dashboard<br/>React]
    end

    subgraph Cloudflare
        W[Worker API<br/>Hono]
        J[JobRoom<br/>one per job]
        Z[ZoneIndex<br/>one per city]
        S[SosInbox<br/>one per city]
        KV[(KV<br/>catalog and prices)]
        R2[(R2<br/>photos and documents)]
        H[Hyperdrive]
    end

    DB[(PostgreSQL + PostGIS)]
    G[Google Routes API]
    F[Firebase Cloud Messaging]
    SMS[SMS provider]

    C -->|REST and WebSocket| W
    P -->|REST and WebSocket| W
    O -->|REST and WebSocket| W
    W --> J
    W --> Z
    W --> S
    W --> KV
    W --> R2
    W --> H --> DB
    J --> G
    J --> F
    S --> SMS
    F -.push.-> C
    F -.push.-> P
```

| Layer | Choice |
|---|---|
| Mobile | Flutter, two apps and three shared packages, managed with melos |
| Backend | Cloudflare Workers (TypeScript) and Durable Objects |
| Database | PostgreSQL + PostGIS (Neon or Supabase) through Hyperdrive |
| Maps and ETA | Google Maps SDK and Routes API |
| Push | Firebase Cloud Messaging |
| Dashboard | React + Vite, served by Cloudflare |

### Rules that shape the design

1. **The server owns the job status.** Apps send actions and display what the server says.
2. **A job is accepted exactly once**, and a provider holds one active job at a time.
3. **Roles are checked on the server** for every request.
4. **The client app contains no provider-only code.**
5. **SOS is never blocked**, even when the main database is down.

---

## Job lifecycle

What each side sees as a job moves forward:

![Job lifecycle: what the client app and provider app show at each status](roadside_job_status_lifecycle.svg)

This overview is simplified. It leaves out the `in_transit` step for towing, and card payment comes after launch (cash only at first). The diagram below shows every status, including the exits:

```mermaid
stateDiagram-v2
    [*] --> searching : client confirms
    searching --> offered : provider found
    offered --> searching : declined or 20 s timeout
    offered --> on_the_way : accepted
    on_the_way --> arrived : within 200 m
    arrived --> in_service : start work
    in_service --> completed : other services
    in_service --> in_transit : tow, vehicle loaded
    in_transit --> completed : dropped off
    completed --> [*]

    searching --> no_provider_found : 4 minutes
    searching --> cancelled_by_client : client cancels
    on_the_way --> cancelled_by_client : client cancels
    on_the_way --> cancelled_by_provider : provider cancels
    cancelled_by_provider --> searching : dispatched again
    no_provider_found --> [*]
    cancelled_by_client --> [*]
```

Cancelling is possible from any unfinished status except `in_transit`; the diagram shows only the common paths. Once the vehicle is on the truck, ops has to reassign or close the job. SOS is a flag that can be set in any status, not a status of its own.

---

## Dispatch

```mermaid
sequenceDiagram
    actor Client
    participant Job as JobRoom
    participant Zone as ZoneIndex
    participant Maps as Routes API
    actor Provider

    Client->>Job: Request help
    Job->>Zone: Who is nearby and available?
    Zone-->>Job: Candidates within 5, 10 or 20 km
    Job->>Maps: Rank by driving time
    Maps-->>Job: Top matches
    Job->>Provider: Offer with 20 s countdown
    Provider->>Job: Accept
    Job->>Zone: Claim this provider
    Zone-->>Job: Claimed
    Job-->>Provider: Job is yours
    Job-->>Client: On the way, with ETA
```

A candidate must offer the service, have the right truck type, be available, have been heard from in the last 150 s, and not be suspended. If an offer is declined or expires, the next provider gets it. SOS jobs go to the top three at once. If nobody accepts within 4 minutes, ops is alerted and the client sees a hotline number.

---

## SOS

```mermaid
sequenceDiagram
    actor User
    participant Inbox as SosInbox
    participant Ops as Ops dashboard
    actor Contacts as Emergency contacts
    participant DB as PostgreSQL

    User->>Inbox: Hold SOS for 3 s
    Inbox->>Inbox: Save the event
    Inbox->>Ops: Alarm with location
    Inbox->>Contacts: SMS with live-location link
    Inbox-)DB: Copy, retried until it succeeds
```

The first three steps never touch PostgreSQL. With no internet connection, the app opens a ready-to-send SMS with the coordinates.

**This app does not replace police or ambulance services.**

---

## Data model

The main tables and relationships. The full schema is in [`0001_init.sql`](backend/src/db/migrations/0001_init.sql).

```mermaid
erDiagram
    users ||--o| providers : "can be"
    users ||--o{ vehicles : owns
    users ||--o{ jobs : requests
    users ||--o{ emergency_contacts : saves
    users ||--o{ devices : registers
    providers ||--o{ provider_documents : uploads
    providers ||--o{ jobs : serves
    providers ||--o{ commission_ledger : owes
    vehicles |o--o{ jobs : "is for"
    jobs ||--o{ job_offers : sends
    jobs ||--o{ job_events : logs
    jobs ||--o| payments : "paid by"
    jobs ||--o{ ratings : receives
```

`location_pings` and `sos_alerts` have no foreign keys, so a write to them is never rejected because of a missing related row. Money is stored as integers in the smallest currency unit, and times are in UTC.

---

## Repository layout

```
├── apps/
│   ├── client/          Flutter client app
│   └── provider/        Flutter provider app
├── packages/
│   ├── core/            API client, models, errors
│   ├── domain/          job statuses and rules, pure Dart
│   └── ui_kit/          theme, components, Arabic and English text
├── backend/             Cloudflare Worker, Durable Objects, migrations
├── tool/                app size budget check
├── .github/workflows/   CI
├── AGENTS.md            specification and milestones
└── pubspec.yaml         Dart workspace and melos scripts
```

---

## Getting started

### Requirements

- Flutter 3.50.3 (stable)
- Node.js 22 or later, with Corepack
- Docker, for the local database

### Apps

```bash
flutter pub get
dart run melos run format
dart run melos run analyze
dart run melos run test

cd apps/client && flutter run     # or apps/provider
# The API defaults to http://localhost:8787. For an Android emulator add:
#   --dart-define=API_URL=http://10.0.2.2:8787
```

### Database

```bash
docker run -d --name breakdown-pg --platform linux/amd64 \
  -e POSTGRES_PASSWORD=local -p 127.0.0.1:5432:5432 postgis/postgis:17-3.5

cd backend
corepack pnpm install
DATABASE_URL=postgres://postgres:local@127.0.0.1:5432/postgres corepack pnpm db:migrate
```

Give the container a few seconds to start before migrating.

### Backend

```bash
cd backend
cp dev.vars.example .dev.vars     # local settings, git-ignored
corepack pnpm typecheck
corepack pnpm test                # needs the database above
corepack pnpm dev                 # then open http://localhost:8787/health
```

Login codes are printed in the `pnpm dev` output, because no SMS provider is connected yet.

To approve providers, give your own user the `ops` role in the database, then call `POST /admin/providers/:id/approval`:

```sql
update users set roles = array_append(roles, 'ops') where phone = '<your number>';
```

### Secrets

Never commit secrets. The backend uses `wrangler secret put`, and the apps use `--dart-define-from-file` with a git-ignored file. The list of backend secrets is in [`AGENTS.md`](AGENTS.md).

---

## Continuous integration

The workflow in [`ci.yml`](.github/workflows/ci.yml) runs on pull requests and on pushes to `main` or `master`.

```mermaid
flowchart LR
    T[Push or pull request] --> F[flutter<br/>format, analyze, test]
    T --> B[backend<br/>typecheck, migrate, test]
    T --> S[size<br/>one build per app]
```

**Size budget:** the client app's Android download must stay under 25 MB, and neither app may grow more than 10% above its baseline. The baselines are in `tool/size_baseline.json`. Both apps were about 7 MB when they were recorded, before the login screens were added.

---

## Roadmap

```mermaid
flowchart LR
    M0[M0<br/>Foundation] --> M1[M1<br/>Login and<br/>profiles]
    M1 --> M2[M2<br/>Dispatch<br/>built]
    M2 --> M3[M3<br/>Realtime and<br/>notifications]
    M3 --> M4[M4<br/>Client app]
    M4 --> M5[M5<br/>Provider app]
    M5 --> M6[M6<br/>SOS and<br/>dashboard]
    M6 --> M7[M7<br/>Hardening and<br/>store release]
    style M2 fill:#fde68a,stroke:#b45309,color:#111
```

Task checklists for each milestone are in [`AGENTS.md`](AGENTS.md).

---

## Open decisions

| Decision | Current default |
|---|---|
| Launch city | A single city, `doha` |
| Providers | Independent drivers first, fleets later |
| Pricing | Fixed price per service, plus per-km for towing |
| Payment | Cash at launch |
| Commission rate and unpaid limit | **None. Must be set before launch** |
| Company ID for the app stores | `com.example` placeholder. **Must be changed before the first upload** |
