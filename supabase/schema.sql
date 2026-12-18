create table if not exists public.donations (
  id bigint generated always as identity primary key,
  donor_name text not null check (char_length(btrim(donor_name)) between 1 and 100),
  instrument text not null default 'infaq'
    check (instrument in ('infaq', 'wakaf')),
  amount bigint not null check (amount between 1000 and 1000000000),
  program text not null check (
    program in (
      'Wakaf Pembangunan Masjid & Asrama Putra',
      'Infaq Terikat Pembangunan Masjid & Asrama Putra',
      'Orang Tua Asuh / Konsumsi 110 Santri',
      'Infaq Operasional Pendidikan & Kafalah Guru',
      'Wakaf Produktif Agrobisnis (Bioflok & Domba)'
    )
  ),
  bank_account text not null,
  bank text not null check (
    (bank_account = '7218572957' and bank = 'Bank Syariah Indonesia (BSI)')
    or (bank_account = '1510051671' and bank = 'Bank Muamalat Indonesia (BMI)')
  ),
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint donations_instrument_program_check check (
    (instrument = 'wakaf' and program in (
      'Wakaf Pembangunan Masjid & Asrama Putra',
      'Wakaf Produktif Agrobisnis (Bioflok & Domba)'
    ))
    or (instrument = 'infaq' and program in (
      'Infaq Terikat Pembangunan Masjid & Asrama Putra',
      'Orang Tua Asuh / Konsumsi 110 Santri',
      'Infaq Operasional Pendidikan & Kafalah Guru'
    ))
  )
);

alter table public.donations add column if not exists instrument text;
update public.donations
set instrument = case
  when program in (
    'Wakaf Pembangunan Masjid & Asrama Putra',
    'Wakaf Produktif Agrobisnis (Bioflok & Domba)'
  ) then 'wakaf'
  else 'infaq'
end
where instrument is null;
alter table public.donations alter column instrument set default 'infaq';
alter table public.donations alter column instrument set not null;
alter table public.donations drop constraint if exists donations_program_check;
alter table public.donations add constraint donations_program_check check (
  program in (
    'Wakaf Pembangunan Masjid & Asrama Putra',
    'Infaq Terikat Pembangunan Masjid & Asrama Putra',
    'Orang Tua Asuh / Konsumsi 110 Santri',
    'Infaq Operasional Pendidikan & Kafalah Guru',
    'Wakaf Produktif Agrobisnis (Bioflok & Domba)'
  )
);
alter table public.donations drop constraint if exists donations_instrument_check;
alter table public.donations add constraint donations_instrument_check
  check (instrument in ('infaq', 'wakaf'));
alter table public.donations drop constraint if exists donations_instrument_program_check;
alter table public.donations add constraint donations_instrument_program_check check (
  (instrument = 'wakaf' and program in (
    'Wakaf Pembangunan Masjid & Asrama Putra',
    'Wakaf Produktif Agrobisnis (Bioflok & Domba)'
  ))
  or (instrument = 'infaq' and program in (
    'Infaq Terikat Pembangunan Masjid & Asrama Putra',
    'Orang Tua Asuh / Konsumsi 110 Santri',
    'Infaq Operasional Pendidikan & Kafalah Guru'
  ))
);

create index if not exists donations_created_at_idx
  on public.donations (created_at desc, id desc);
create index if not exists donations_status_idx
  on public.donations (status);

create table if not exists public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade
);

create table if not exists public.site_content (
  id boolean primary key default true check (id),
  transparency_message text not null
    check (char_length(btrim(transparency_message)) between 20 and 1200),
  whatsapp_number text not null check (whatsapp_number ~ '^[0-9]{8,15}$'),
  updated_at timestamptz not null default now()
);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists donations_set_updated_at on public.donations;
create trigger donations_set_updated_at
  before update on public.donations
  for each row execute function public.set_updated_at();

drop trigger if exists site_content_set_updated_at on public.site_content;
create trigger site_content_set_updated_at
  before update on public.site_content
  for each row execute function public.set_updated_at();

insert into public.site_content (id, transparency_message, whatsapp_number)
values (
  true,
  'Saat ini lembaga filantropi yang sebelumnya menaungi pembiayaan rutin pesantren tengah vakum, sementara 80% dari 110 santri berasal dari keluarga prasejahtera tanpa dipungut biaya khusus. Oleh karena itu, Yayasan membuka seluas-luasnya pintu kolaborasi infaq, sedekah operasional, dan wakaf produktif agar kegiatan belajar santri terus berlanjut dan berkembang.',
  '6285210738001'
)
on conflict (id) do nothing;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.admins
    where user_id = (select auth.uid())
  );
$$;

create or replace function public.admin_donation_summary()
returns table (
  total bigint,
  pending bigint,
  confirmed bigint,
  rejected bigint,
  confirmed_amount numeric
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (select public.is_admin()) then
    raise exception 'Administrator access required' using errcode = '42501';
  end if;

  return query
  select
    count(*) as total,
    count(*) filter (where status = 'pending') as pending,
    count(*) filter (where status = 'confirmed') as confirmed,
    count(*) filter (where status = 'rejected') as rejected,
    coalesce(sum(amount) filter (where status = 'confirmed'), 0) as confirmed_amount
  from public.donations;
end;
$$;

revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to authenticated;
revoke all on function public.admin_donation_summary() from public;
grant execute on function public.admin_donation_summary() to authenticated;

alter table public.donations enable row level security;
alter table public.admins enable row level security;
alter table public.site_content enable row level security;

drop policy if exists "Public can submit pending donation confirmations" on public.donations;
create policy "Public can submit pending donation confirmations"
  on public.donations for insert to anon, authenticated
  with check (status = 'pending');

drop policy if exists "Admins can view donation confirmations" on public.donations;
create policy "Admins can view donation confirmations"
  on public.donations for select to authenticated
  using ((select public.is_admin()));

drop policy if exists "Admins can update donation status" on public.donations;
create policy "Admins can update donation status"
  on public.donations for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

drop policy if exists "Admins can view their own admin record" on public.admins;
create policy "Admins can view their own admin record"
  on public.admins for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Public can read site content" on public.site_content;
create policy "Public can read site content"
  on public.site_content for select to anon, authenticated
  using (true);

drop policy if exists "Admins can update site content" on public.site_content;
create policy "Admins can update site content"
  on public.site_content for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

revoke all on public.donations, public.admins, public.site_content from anon, authenticated;
grant insert (donor_name, amount, instrument, program, bank, bank_account)
  on public.donations to anon, authenticated;
grant select on public.donations to authenticated;
grant update (status) on public.donations to authenticated;
grant select on public.admins to authenticated;
grant select on public.site_content to anon, authenticated;
grant update (transparency_message, whatsapp_number)
  on public.site_content to authenticated;

-- ===== Batas spam formulir konfirmasi =====

-- 1) Catatan singkat kiriman per perangkat (alamat IP disimpan sebagai hash md5, dihapus otomatis setelah 1 hari).
create table if not exists public.donation_rate_log (
  id bigint generated always as identity primary key,
  client_key text not null,
  created_at timestamptz not null default now()
);
create index if not exists donation_rate_log_key_time_idx
  on public.donation_rate_log (client_key, created_at desc);
create index if not exists donation_rate_log_time_idx
  on public.donation_rate_log (created_at desc);
alter table public.donation_rate_log enable row level security;
revoke all on public.donation_rate_log from anon, authenticated;

-- 2) Batas: maksimal 10 konfirmasi per perangkat per 10 menit, dan 120 konfirmasi per jam untuk seluruh situs.
create or replace function public.limit_donation_confirmations()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  headers json;
  v_client_ip text;
  v_client_key text;
  v_recent_for_client integer;
  v_recent_total integer;
begin
  if (select public.is_admin()) then
    return new;
  end if;

  begin
    headers := nullif(current_setting('request.headers', true), '')::json;
  exception when others then
    headers := null;
  end;

  v_client_ip := coalesce(
    nullif(btrim(split_part(headers ->> 'x-forwarded-for', ',', 1)), ''),
    nullif(btrim(headers ->> 'cf-connecting-ip'), ''),
    'tidak-diketahui'
  );
  v_client_key := md5(v_client_ip);

  delete from public.donation_rate_log where created_at < now() - interval '1 day';

  select count(*) into v_recent_for_client
  from public.donation_rate_log
  where donation_rate_log.client_key = v_client_key
    and created_at > now() - interval '10 minutes';
  if v_recent_for_client >= 10 then
    raise exception 'Terlalu banyak konfirmasi dari perangkat ini. Silakan coba lagi 10 menit lagi atau hubungi pengurus via WhatsApp.'
      using errcode = 'P0001';
  end if;

  select count(*) into v_recent_total
  from public.donation_rate_log
  where created_at > now() - interval '1 hour';
  if v_recent_total >= 120 then
    raise exception 'Formulir konfirmasi sedang ramai. Silakan konfirmasi langsung via WhatsApp pengurus.'
      using errcode = 'P0001';
  end if;

  insert into public.donation_rate_log (client_key) values (v_client_key);
  return new;
end;
$$;

revoke all on function public.limit_donation_confirmations() from public, anon, authenticated;

drop trigger if exists donations_limit_confirmations on public.donations;
create trigger donations_limit_confirmations
  before insert on public.donations
  for each row execute function public.limit_donation_confirmations();

-- 3) Nominal wajar (Rp1.000 s.d. Rp1.000.000.000) dan nama tanpa tautan.
--    NOT VALID: data lama tidak diperiksa ulang, hanya kiriman baru.
alter table public.donations drop constraint if exists donations_amount_check;
alter table public.donations add constraint donations_amount_check
  check (amount between 1000 and 1000000000) not valid;

alter table public.donations drop constraint if exists donations_donor_name_no_links;
alter table public.donations add constraint donations_donor_name_no_links
  check (donor_name !~* '(https?://|www\.|[<>])') not valid;

