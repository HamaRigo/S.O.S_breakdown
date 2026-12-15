-- One row per phone. The code is stored only as a keyed hash.
create table otp_codes (
  phone        text primary key,
  code_hash    text,
  expires_at   timestamptz not null,
  attempts     integer not null default 0,
  sent_count   integer not null default 1,
  window_start timestamptz not null default now(),
  last_sent_at timestamptz not null default now()
);
