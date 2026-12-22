-- Kosanku database schema for Supabase (PostgreSQL)
-- Run this entire file in Supabase Dashboard > SQL Editor > New query.
-- Safe to re-run: tables, indexes, functions and policies use IF NOT EXISTS / DROP POLICY.

create table if not exists public.rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  description text not null default '',
  price_per_night bigint not null check (price_per_night >= 0),
  capacity integer not null check (capacity > 0),
  total_units integer not null default 1 check (total_units >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  role text not null default 'staff' check (role in ('admin', 'staff')),
  created_at timestamptz not null default now()
);

create table if not exists public.guests (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  phone text not null unique,
  email text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.reservations (
  id uuid primary key default gen_random_uuid(),
  guest_id uuid references public.guests(id) on delete set null,
  booking_code text not null unique,
  room_id uuid not null references public.rooms(id),
  guest_name text not null,
  guest_phone text not null,
  guest_email text,
  check_in date not null,
  check_out date not null,
  guests integer not null check (guests > 0),
  total_amount bigint not null check (total_amount >= 0),
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'checked_in', 'checked_out', 'cancelled')),
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint reservations_valid_dates check (check_out > check_in)
);

alter table public.reservations add column if not exists payment_status text not null default 'unpaid' check (payment_status in ('unpaid', 'paid', 'refunded'));

alter table public.reservations
  add column if not exists guest_id uuid references public.guests(id) on delete set null;

create index if not exists reservations_room_dates_idx
  on public.reservations (room_id, check_in, check_out);
create index if not exists reservations_status_idx
  on public.reservations (status);
create index if not exists reservations_created_at_idx
  on public.reservations (created_at desc);

insert into public.rooms (code, name, description, price_per_night, capacity, total_units)
values
  ('STD', 'Standard Room', 'AC • Wi-Fi • TV • Kamar mandi dalam', 350000, 2, 4),
  ('DLX', 'Deluxe Room', 'AC • Wi-Fi • Smart TV • Sarapan • Balkon', 500000, 2, 2),
  ('FAM', 'Family Suite', '2 Bed • AC • Wi-Fi • Ruang tamu • Sarapan', 750000, 4, 1)
on conflict (code) do nothing;

create or replace function public.is_kosanku_staff()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.role in ('admin', 'staff')
  );
$$;

alter table public.rooms enable row level security;
alter table public.profiles enable row level security;
alter table public.guests enable row level security;
alter table public.reservations enable row level security;

drop policy if exists "active rooms are visible to visitors" on public.rooms;
create policy "active rooms are visible to visitors"
on public.rooms for select to anon, authenticated
using (is_active = true);

drop policy if exists "staff can manage rooms" on public.rooms;
create policy "staff can manage rooms"
on public.rooms for all to authenticated
using (public.is_kosanku_staff())
with check (public.is_kosanku_staff());

drop policy if exists "staff can manage guests" on public.guests;
create policy "staff can manage guests"
on public.guests for all to authenticated
using (public.is_kosanku_staff())
with check (public.is_kosanku_staff());

drop policy if exists "staff can view reservations" on public.reservations;
create policy "staff can view reservations"
on public.reservations for all to authenticated
using (public.is_kosanku_staff())
with check (public.is_kosanku_staff());

drop policy if exists "users can read their own profile" on public.profiles;
create policy "users can read their own profile"
on public.profiles for select to authenticated
using (id = auth.uid() or public.is_kosanku_staff());

drop policy if exists "admins can manage profiles" on public.profiles;
create policy "admins can manage profiles"
on public.profiles for all to authenticated
using (
  exists (select 1 from public.profiles admin_profile
          where admin_profile.id = auth.uid() and admin_profile.role = 'admin')
)
with check (
  exists (select 1 from public.profiles admin_profile
          where admin_profile.id = auth.uid() and admin_profile.role = 'admin')
);

grant select on public.rooms to anon, authenticated;
grant insert, update, delete on public.rooms to authenticated;
grant select, insert, update, delete on public.reservations to authenticated;
grant select, insert, update, delete on public.guests to authenticated;
grant select, insert, update, delete on public.profiles to authenticated;

create or replace function public.create_kosanku_reservation(
  p_room_id uuid,
  p_guest_name text,
  p_guest_phone text,
  p_guest_email text,
  p_check_in date,
  p_check_out date,
  p_guests integer
)
returns table (booking_code text, status text, total_amount bigint)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_room public.rooms%rowtype;
  v_active_count integer;
  v_booking_code text;
  v_total bigint;
  v_guest_id uuid;
begin
  if coalesce(trim(p_guest_name), '') = '' then
    raise exception 'Nama tamu wajib diisi.';
  end if;
  if coalesce(trim(p_guest_phone), '') = '' then
    raise exception 'Nomor telepon wajib diisi.';
  end if;
  if p_check_in is null or p_check_out is null or p_check_out <= p_check_in then
    raise exception 'Tanggal check-out harus setelah check-in.';
  end if;
  if p_guests is null or p_guests < 1 then
    raise exception 'Jumlah tamu tidak valid.';
  end if;

  -- Serialize reservations for the same room type so two simultaneous requests
  -- cannot both consume the final available room.
  select * into v_room
  from public.rooms r
  where r.id = p_room_id and r.is_active = true
  for update;

  if not found then
    raise exception 'Tipe kamar tidak ditemukan atau tidak aktif.';
  end if;
  if p_guests > v_room.capacity then
    raise exception 'Jumlah tamu melebihi kapasitas kamar.';
  end if;

  select count(*) into v_active_count
  from public.reservations r
  where r.room_id = p_room_id
    and r.status in ('pending', 'confirmed', 'checked_in')
    and r.check_in < p_check_out
    and r.check_out > p_check_in;

  if v_active_count >= v_room.total_units then
    raise exception 'Kamar tidak tersedia pada tanggal tersebut.';
  end if;

  insert into public.guests (full_name, phone, email)
  values (trim(p_guest_name), trim(p_guest_phone), nullif(trim(coalesce(p_guest_email, '')), ''))
  on conflict (phone) do update
    set full_name = excluded.full_name,
        email = excluded.email,
        updated_at = now()
  returning id into v_guest_id;

  v_total := v_room.price_per_night * (p_check_out - p_check_in);
  v_booking_code := 'KSK-' || to_char(current_timestamp, 'YYYYMMDD') || '-' ||
                    upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));

  insert into public.reservations (
    booking_code, room_id, guest_id, guest_name, guest_phone, guest_email,
    check_in, check_out, guests, total_amount, status
  ) values (
    v_booking_code, p_room_id, v_guest_id, trim(p_guest_name), trim(p_guest_phone),
    nullif(trim(coalesce(p_guest_email, '')), ''),
    p_check_in, p_check_out, p_guests, v_total, 'pending'
  );

  booking_code := v_booking_code;
  status := 'pending';
  total_amount := v_total;
  return next;
end;
$$;


create or replace function public.is_kosanku_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  );
$$;

drop policy if exists "admins can manage profiles" on public.profiles;
create policy "admins can manage profiles"
on public.profiles for all to authenticated
using (public.is_kosanku_admin())
with check (public.is_kosanku_admin());

create or replace function public.get_room_availability(
  p_check_in date,
  p_check_out date
)
returns table (room_id uuid, available_units integer)
language sql
stable
security definer
set search_path = public
as $$
  select rm.id,
    greatest(rm.total_units - count(r.id)::integer, 0) as available_units
  from public.rooms rm
  left join public.reservations r
    on r.room_id = rm.id
   and r.status in ('pending', 'confirmed', 'checked_in')
   and r.check_in < p_check_out
   and r.check_out > p_check_in
  where rm.is_active = true
    and p_check_out > p_check_in
  group by rm.id, rm.total_units;
$$;

revoke all on function public.is_kosanku_admin() from public;
revoke all on function public.get_room_availability(date, date) from public;
grant execute on function public.is_kosanku_admin() to authenticated;
grant execute on function public.get_room_availability(date, date) to anon, authenticated;

create or replace function public.get_kosanku_report_summary(
  p_start_date date,
  p_end_date date
)
returns table (
  total_reservations bigint,
  pending_reservations bigint,
  checked_in_reservations bigint,
  paid_revenue bigint,
  total_guests bigint
)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_kosanku_staff() then
    raise exception 'Akses petugas diperlukan.';
  end if;
  return query
  select
    count(*)::bigint,
    count(*) filter (where r.status = 'pending')::bigint,
    count(*) filter (where r.status = 'checked_in')::bigint,
    coalesce(sum(r.total_amount) filter (where r.payment_status = 'paid'), 0)::bigint,
    coalesce(sum(r.guests), 0)::bigint
  from public.reservations r
  where r.created_at::date >= p_start_date
    and r.created_at::date < p_end_date;
end;
$$;

create or replace function public.get_kosanku_booking_status(p_booking_code text)
returns table (
  booking_code text,
  room_name text,
  check_in date,
  check_out date,
  guests integer,
  total_amount bigint,
  status text
)
language sql
stable
security definer
set search_path = public
as $$
  select r.booking_code, rm.name, r.check_in, r.check_out,
         r.guests, r.total_amount, r.status
  from public.reservations r
  join public.rooms rm on rm.id = r.room_id
  where r.booking_code = upper(trim(coalesce(p_booking_code, '')))
  limit 1;
$$;

revoke all on function public.is_kosanku_staff() from public;
revoke all on function public.create_kosanku_reservation(uuid, text, text, text, date, date, integer) from public;
revoke all on function public.get_kosanku_booking_status(text) from public;
revoke all on function public.get_kosanku_report_summary(date, date) from public;
grant execute on function public.is_kosanku_staff() to authenticated;
grant execute on function public.create_kosanku_reservation(uuid, text, text, text, date, date, integer) to anon, authenticated;
grant execute on function public.get_kosanku_booking_status(text) to anon, authenticated;
grant execute on function public.get_kosanku_report_summary(date, date) to authenticated;

-- IMPORTANT:
-- 1) Create your first user in Supabase Authentication > Users.
-- 2) Promote that user to admin by inserting their Auth user UUID:
--    insert into public.profiles (id, full_name, role)
--    values ('PASTE-AUTH-USER-UUID-HERE', 'Nama Admin', 'admin');
-- 3) Disable public sign-ups in Authentication settings. Create staff accounts
--    from the Supabase dashboard and give each account a staff profile.
