-- Dhan Manager cloud storage.
-- One row per signed-in owner holds the whole data set (farmers, slips,
-- payments, stock, labour, settings) as JSON, plus a revision number so that
-- two devices can never overwrite each other's entries.
--
-- Run once in Supabase: Dashboard -> SQL Editor -> New query -> paste -> Run.

create table if not exists public.dhan_store (
  owner      uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  data       jsonb       not null,
  rev        bigint      not null default 1,
  updated_at timestamptz not null default now()
);

-- Only the signed-in owner can see or change their own row. Nobody else,
-- and nobody without signing in, can read anything.
alter table public.dhan_store enable row level security;

drop policy if exists "owner can read" on public.dhan_store;
create policy "owner can read" on public.dhan_store
  for select to authenticated using (owner = (select auth.uid()));

drop policy if exists "owner can add" on public.dhan_store;
create policy "owner can add" on public.dhan_store
  for insert to authenticated with check (owner = (select auth.uid()));
drop policy if exists "owner can change" on public.dhan_store;
create policy "owner can change" on public.dhan_store
  for update to authenticated
  using (owner = (select auth.uid()))
  with check (owner = (select auth.uid()));

-- No deleting, and nothing at all without signing in. The app saves through
-- save_dhan_data() below, which checks the revision.
revoke all on public.dhan_store from anon, authenticated;
grant select, insert, update on public.dhan_store to authenticated;

-- Save the whole data set. p_base_rev is the revision this device loaded
-- (0 when there is no row yet). If another device saved in between, nothing
-- is written and the error 'DHAN_CONFLICT' is raised.
create or replace function public.save_dhan_data(p_data jsonb, p_base_rev bigint)
returns bigint
language plpgsql
security invoker
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  new_rev bigint;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if p_data is null or p_data->>'app' is distinct from 'Dhan Manager' then
    raise exception 'not dhan manager data' using errcode = '22023';
  end if;

  if p_base_rev = 0 then
    insert into public.dhan_store (owner, data, rev)
    values (uid, p_data, 1)
    on conflict (owner) do nothing
    returning rev into new_rev;
  else
    update public.dhan_store
       set data = p_data, rev = rev + 1, updated_at = now()
     where owner = uid and rev = p_base_rev
    returning rev into new_rev;
  end if;

  if new_rev is null then
    raise exception 'DHAN_CONFLICT' using errcode = '40001';
  end if;
  return new_rev;
end;
$$;

revoke all on function public.save_dhan_data(jsonb, bigint) from public, anon;
grant execute on function public.save_dhan_data(jsonb, bigint) to authenticated;

-- Daily history copies (last 90 days kept), like data/backups on the computer.
create table if not exists public.dhan_backups (
  owner  uuid not null references auth.users (id) on delete cascade,
  day    date not null default (now() at time zone 'Asia/Kolkata')::date,
  data   jsonb not null,
  saved_at timestamptz not null default now(),
  primary key (owner, day)
);
alter table public.dhan_backups enable row level security;
drop policy if exists "owner can read backups" on public.dhan_backups;
create policy "owner can read backups" on public.dhan_backups
  for select to authenticated using (owner = (select auth.uid()));
revoke all on public.dhan_backups from anon, authenticated;
grant select on public.dhan_backups to authenticated;

create or replace function public.dhan_keep_backup()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.dhan_backups (owner, day, data)
  values (new.owner, (now() at time zone 'Asia/Kolkata')::date, new.data)
  on conflict (owner, day) do update set data = excluded.data, saved_at = now();
  delete from public.dhan_backups
   where owner = new.owner and day < (now() at time zone 'Asia/Kolkata')::date - 90;
  return new;
end;
$$;

drop trigger if exists dhan_store_backup on public.dhan_store;
create trigger dhan_store_backup
  after insert or update on public.dhan_store
  for each row execute function public.dhan_keep_backup();

-- The backup function only runs as a trigger; nobody can call it directly.
revoke all on function public.dhan_keep_backup() from public, anon, authenticated;
