-- 6767: minimal room and player tables for the multiplayer lobby.
-- This schema has been applied to the project's Supabase database.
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

create index if not exists players_room_code_joined_at_idx on public.players(room_code, joined_at);

alter table public.rooms enable row level security;
alter table public.players enable row level security;

drop policy if exists "Public can read rooms" on public.rooms;
create policy "Public can read rooms" on public.rooms for select to anon using (true);
drop policy if exists "Public can create rooms" on public.rooms;
create policy "Public can create rooms" on public.rooms for insert to anon with check (true);

drop policy if exists "Public can read players" on public.players;
create policy "Public can read players" on public.players for select to anon using (true);
drop policy if exists "Public can join rooms" on public.players;
create policy "Public can join rooms" on public.players for insert to anon with check (true);
drop policy if exists "Public can update readiness" on public.players;
create policy "Public can update readiness" on public.players for update to anon using (true) with check (true);
drop policy if exists "Public can leave rooms" on public.players;
create policy "Public can leave rooms" on public.players for delete to anon using (true);

grant select, insert on public.rooms to anon;
grant select, insert, update, delete on public.players to anon;

-- Lobby membership changes are sent to connected phones in real time.
alter publication supabase_realtime add table public.players;

-- Limit a lobby to 16 participants, including its host.
create or replace function public.enforce_room_player_limit()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  player_count integer;
begin
  perform pg_advisory_xact_lock(hashtextextended(new.room_code, 0));
  select count(*) into player_count from public.players where room_code = new.room_code;
  if player_count >= 16 then
    raise exception 'В комнате уже максимум 16 игроков.';
  end if;
  return new;
end;
$$;

drop trigger if exists players_limit_per_room on public.players;
create trigger players_limit_per_room
before insert on public.players
for each row execute function public.enforce_room_player_limit();
