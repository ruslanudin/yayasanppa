-- Batas spam untuk formulir konfirmasi infaq/wakaf.
-- Aman dijalankan berkali-kali. Jalankan seluruh isi file ini di Supabase SQL Editor.
begin;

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

notify pgrst, 'reload schema';
commit;
