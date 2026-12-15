create extension if not exists postgis;

create table users (
  id         uuid primary key default gen_random_uuid(),
  phone      text not null unique,
  name       text,
  lang       text not null default 'ar',
  roles      text[] not null default '{client}',
  created_at timestamptz not null default now()
);

create table providers (
  user_id     uuid primary key references users,
  services    text[] not null default '{}',
  truck_type  text,
  truck_plate text,
  verified    boolean not null default false,
  suspended   boolean not null default false,
  rating      numeric,
  created_at  timestamptz not null default now()
);

create table provider_documents (
  id          uuid primary key default gen_random_uuid(),
  provider_id uuid not null references providers,
  type        text not null,
  r2_key      text not null,
  status      text not null default 'pending',
  reviewed_by uuid references users
);

create table vehicles (
  id        uuid primary key default gen_random_uuid(),
  client_id uuid not null references users,
  make      text not null,
  model     text not null,
  colour    text not null,
  plate     text not null,
  is_ev     boolean not null default false
);

create table jobs (
  id               uuid primary key default gen_random_uuid(),
  client_id        uuid not null references users,
  provider_id      uuid references providers,
  vehicle_id       uuid references vehicles,
  service          text not null,
  issues           text[] not null default '{}',
  notes            text,
  photos           text[] not null default '{}',
  pickup           geography(Point, 4326) not null,
  pickup_note      text,
  travel_direction text,
  dropoff          geography(Point, 4326),
  status           text not null default 'searching' check (status in (
    'searching', 'offered', 'on_the_way', 'arrived', 'in_service', 'in_transit',
    'completed', 'cancelled_by_client', 'cancelled_by_provider', 'no_provider_found')),
  sos_flag         boolean not null default false,
  price_estimate   integer,
  final_price      integer check (final_price >= 0),
  payment_method   text,
  created_at       timestamptz not null default now(),
  offered_at       timestamptz,
  accepted_at      timestamptz,
  arrived_at       timestamptz,
  started_at       timestamptz,
  loaded_at        timestamptz,
  completed_at     timestamptz,
  cancelled_at     timestamptz,
  cancelled_by     text,
  cancel_reason    text
);
create index jobs_client_idx on jobs (client_id, created_at desc);
create index jobs_provider_idx on jobs (provider_id, created_at desc);

-- Backstop for golden rule 2: one active job per provider.
create unique index one_active_job_per_provider on jobs (provider_id)
  where status in ('on_the_way', 'arrived', 'in_service', 'in_transit');

create table job_offers (
  id           bigserial primary key,
  job_id       uuid not null references jobs,
  provider_id  uuid not null references providers,
  wave         integer not null,
  sent_at      timestamptz not null default now(),
  response     text check (response in ('accepted', 'declined', 'expired')),
  responded_at timestamptz
);
create index job_offers_job_idx on job_offers (job_id);

create table job_events (
  id         bigserial primary key,
  job_id     uuid not null references jobs,
  type       text not null,
  actor      uuid references users,
  location   geography(Point, 4326),
  created_at timestamptz not null default now()
);
create index job_events_job_idx on job_events (job_id, created_at);

create table location_pings (
  provider_id uuid not null,
  job_id      uuid,
  point       geography(Point, 4326) not null,
  heading     integer,
  speed       real,
  recorded_at timestamptz not null
) partition by range (recorded_at);
-- Catches every row until a scheduled task creates daily partitions.
create table location_pings_default partition of location_pings default;
create index location_pings_job_idx on location_pings (job_id, recorded_at);

-- No foreign keys: an SOS copy must never be rejected.
create table sos_alerts (
  id         uuid primary key default gen_random_uuid(),
  job_id     uuid,
  raised_by  uuid not null,
  location   geography(Point, 4326) not null,
  status     text not null default 'open' check (status in ('open', 'acknowledged', 'resolved')),
  handled_by uuid,
  created_at timestamptz not null default now()
);

create table emergency_contacts (
  id      uuid primary key default gen_random_uuid(),
  user_id uuid not null references users,
  name    text not null,
  phone   text not null
);

create table payments (
  id           uuid primary key default gen_random_uuid(),
  job_id       uuid not null unique references jobs,
  amount       integer not null check (amount >= 0),
  method       text not null,
  confirmed_by uuid references users,
  confirmed_at timestamptz
);

create table ratings (
  id         uuid primary key default gen_random_uuid(),
  job_id     uuid not null references jobs,
  from_user  uuid not null references users,
  to_user    uuid not null references users,
  stars      integer not null check (stars between 1 and 5),
  comment    text,
  created_at timestamptz not null default now(),
  unique (job_id, from_user)
);

create table devices (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references users,
  app        text not null check (app in ('client', 'provider')),
  platform   text not null,
  fcm_token  text not null unique,
  updated_at timestamptz not null default now()
);

create table commission_ledger (
  id          bigserial primary key,
  provider_id uuid not null references providers,
  job_id      uuid references jobs,
  type        text not null check (type in ('charge', 'settlement')),
  amount      integer not null check (amount >= 0),
  recorded_by uuid references users,
  created_at  timestamptz not null default now(),
  unique (job_id, type)
);
