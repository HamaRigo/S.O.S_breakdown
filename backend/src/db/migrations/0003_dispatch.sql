-- A client has one open job at a time.
create unique index one_open_job_per_client on jobs (client_id)
  where status in ('searching', 'offered', 'on_the_way', 'arrived', 'in_service', 'in_transit');

-- Lets JobRoom repeat a copy without creating duplicates.
alter table job_events add column seq integer not null default 0;
create unique index job_events_seq on job_events (job_id, seq);
create unique index job_offers_wave on job_offers (job_id, provider_id, wave);
