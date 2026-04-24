-- UniQueue basic schema

create table if not exists public.services (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  prefix text not null
);

create table if not exists public.windows (
  id uuid primary key default gen_random_uuid(),
  service_id uuid references public.services(id) on delete cascade,
  name text not null
);

create table if not exists public.tickets (
  id uuid primary key default gen_random_uuid(),
  service_id uuid references public.services(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  number int not null,
  code text not null,
  window_name text,
  window_id uuid references public.windows(id) on delete set null,
  status text not null default 'waiting',
  created_at timestamptz default now(),
  called_at timestamptz
);

create index if not exists tickets_service_status_idx
  on public.tickets(service_id, status, number);

create unique index if not exists tickets_service_number_idx
  on public.tickets(service_id, number);

create unique index if not exists windows_service_name_idx
  on public.windows(service_id, name);

create unique index if not exists services_name_idx
  on public.services(name);

-- Seed services
insert into public.services (name, prefix) values
  ('Clinic', 'M'),
  ('Cashier', 'C'),
  ('Registrar', 'R')
on conflict do nothing;

-- Seed 3 windows for each service
insert into public.windows (service_id, name)
select s.id, 'Window 1' from public.services s
union all
select s.id, 'Window 2' from public.services s
union all
select s.id, 'Window 3' from public.services s
on conflict do nothing;

-- Note: This schema keeps RLS off for simplicity while prototyping.
-- When ready, enable RLS and add policies for students and staff.
