-- UniQueue schema update for auth + RLS

-- Add user_id to tickets
alter table public.tickets
  add column if not exists user_id uuid references auth.users(id) on delete set null;

-- Profiles table to store roles
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('student','medical','cashier','registrar')),
  created_at timestamptz default now()
);

create index if not exists profiles_role_idx
  on public.profiles(role);

-- Helper function to check role
create or replace function public.has_role(role_name text)
returns boolean
language sql
stable
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = role_name
  );
$$;

-- Enable RLS
alter table public.services enable row level security;
alter table public.windows enable row level security;
alter table public.tickets enable row level security;
alter table public.profiles enable row level security;

-- Services and windows: all authenticated users can read
DROP POLICY IF EXISTS "services read" ON public.services;
create policy "services read" on public.services
  for select
  to authenticated
  using (true);

DROP POLICY IF EXISTS "windows read" ON public.windows;
create policy "windows read" on public.windows
  for select
  to authenticated
  using (true);

-- Staff can manage services and windows (CRUD)
DROP POLICY IF EXISTS "services write staff" ON public.services;
create policy "services write staff" on public.services
  for all
  to authenticated
  using (has_role('medical') or has_role('cashier') or has_role('registrar'))
  with check (has_role('medical') or has_role('cashier') or has_role('registrar'));

DROP POLICY IF EXISTS "windows write staff" ON public.windows;
create policy "windows write staff" on public.windows
  for all
  to authenticated
  using (has_role('medical') or has_role('cashier') or has_role('registrar'))
  with check (has_role('medical') or has_role('cashier') or has_role('registrar'));

-- Profiles: users can read and write their own profile
DROP POLICY IF EXISTS "profiles read own" ON public.profiles;
create policy "profiles read own" on public.profiles
  for select
  to authenticated
  using (id = auth.uid());

DROP POLICY IF EXISTS "profiles insert own" ON public.profiles;
create policy "profiles insert own" on public.profiles
  for insert
  to authenticated
  with check (id = auth.uid());

DROP POLICY IF EXISTS "profiles update own" ON public.profiles;
create policy "profiles update own" on public.profiles
  for update
  to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- Tickets: all authenticated users can read
DROP POLICY IF EXISTS "tickets read" ON public.tickets;
create policy "tickets read" on public.tickets
  for select
  to authenticated
  using (true);

-- Students can create tickets for themselves
DROP POLICY IF EXISTS "tickets insert student" ON public.tickets;
create policy "tickets insert student" on public.tickets
  for insert
  to authenticated
  with check (has_role('student') and user_id = auth.uid());

-- Staff can update tickets (call next, no show, done)
DROP POLICY IF EXISTS "tickets update staff" ON public.tickets;
create policy "tickets update staff" on public.tickets
  for update
  to authenticated
  using (has_role('medical') or has_role('cashier') or has_role('registrar'))
  with check (has_role('medical') or has_role('cashier') or has_role('registrar'));
