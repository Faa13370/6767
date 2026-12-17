-- 6767: minimal room and player tables for the first multiplayer prototype.
-- Run this file in Supabase Dashboard -> SQL Editor.
create table if not exists public.rooms (
  code text primary key check (code ~ '^[0-9]{6}$'),
  host_name text not null check (char_length(host_name) between 1 and 20),
  created_at timestamptz not null default now()
);

create table if not exists public.players (
  id uuid primary key default gen_random_uuid(),
  room_code text not null references public.rooms(code) on delete cascade,
  name text not null check (char_length(name) between 1 and 20),
  is_host boolean not null default false,
  is_ready boolean not null default false,
  joined_at timestamptz not null default now()
);

create index if not exists players_room_code_idx on public.players(room_code);

alter table public.rooms enable row level security;
alter table public.players enable row level security;

-- Prototype policies: anyone with the public anon key can join and read rooms.
-- Do not store sensitive personal information in these tables.
drop policy if exists "rooms_select_public" on public.rooms;
create policy "rooms_select_public" on public.rooms for select to anon using (true);
drop policy if exists "rooms_insert_public" on public.rooms;
create policy "rooms_insert_public" on public.rooms for insert to anon with check (true);
drop policy if exists "rooms_delete_public" on public.rooms;
create policy "rooms_delete_public" on public.rooms for delete to anon using (true);

drop policy if exists "players_select_public" on public.players;
create policy "players_select_public" on public.players for select to anon using (true);
drop policy if exists "players_insert_public" on public.players;
create policy "players_insert_public" on public.players for insert to anon with check (true);
drop policy if exists "players_update_public" on public.players;
create policy "players_update_public" on public.players for update to anon using (true) with check (true);
drop policy if exists "players_delete_public" on public.players;
create policy "players_delete_public" on public.players for delete to anon using (true);

-- Enable Supabase Realtime for live lobby updates.
do $$
begin
  alter publication supabase_realtime add table public.rooms;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.players;
exception when duplicate_object then null;
end $$;
