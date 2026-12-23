-- Bintang Peradaban: Program Orang Tua Asuh Santri.
-- Aman dijalankan berkali-kali. Jalankan seluruh isi file ini di Supabase SQL Editor.
-- Membutuhkan fungsi public.is_admin() dan public.set_updated_at() dari supabase/schema.sql.
begin;

-- 1) Pengaturan halaman (satu baris): progres kursi, rekening program, tautan proposal.
--    Tautan proposal kosong sampai pengurus mengisinya di panel admin.
create table if not exists public.bintang_settings (
  id boolean primary key default true check (id),
  target_kursi integer not null default 30 check (target_kursi between 1 and 1000),
  kursi_terdanai integer not null default 0 check (kursi_terdanai between 0 and 1000),
  santri_asuh integer not null default 0 check (santri_asuh between 0 and 1000),
  rekening_bank text check (rekening_bank is null or char_length(btrim(rekening_bank)) between 2 and 80),
  rekening_nomor text check (rekening_nomor is null or rekening_nomor ~ '^[0-9]{6,20}$'),
  rekening_atas_nama text check (rekening_atas_nama is null or char_length(btrim(rekening_atas_nama)) between 3 and 120),
  proposal_url text check (proposal_url is null or proposal_url ~ '^https://[^\s<>"]+$' and char_length(proposal_url) <= 500),
  updated_at timestamptz not null default now(),
  constraint bintang_settings_rekening_lengkap check (
    (rekening_bank is null and rekening_nomor is null and rekening_atas_nama is null)
    or (rekening_bank is not null and rekening_nomor is not null and rekening_atas_nama is not null)
  )
);

-- Rekening awal: rekening BSI a.n. Pesantren Peradaban Assalam yang sudah tercantum di situs yayasan.
insert into public.bintang_settings (id, rekening_bank, rekening_nomor, rekening_atas_nama)
values (true, 'Bank Syariah Indonesia (BSI)', '7218572957', 'Pesantren Peradaban Assalam')
on conflict (id) do nothing;

drop trigger if exists bintang_settings_set_updated_at on public.bintang_settings;
create trigger bintang_settings_set_updated_at
  before update on public.bintang_settings
  for each row execute function public.set_updated_at();

-- 2) Komitmen calon orang tua asuh dari formulir halaman.
create table if not exists public.bintang_komitmen (
  id bigint generated always as identity primary key,
  nama text not null check (char_length(btrim(nama)) between 2 and 100),
  kontak text not null check (char_length(btrim(kontak)) between 6 and 100),
  domisili text check (domisili is null or char_length(btrim(domisili)) <= 100),
  skema text not null check (skema in ('penuh', 'bersama', 'bebas')),
  nominal bigint not null check (nominal between 10000 and 1000000000),
  frekuensi text not null check (frekuensi in ('bulanan', 'semester', 'tahunan', 'sekali')),
  lama_komitmen text not null check (lama_komitmen in ('6', '12', '24', 'sampai_lulus', 'sekali')),
  tampilkan_nama boolean not null default false,
  catatan text check (catatan is null or char_length(catatan) <= 500),
  status text not null default 'baru' check (status in ('baru', 'dihubungi', 'aktif', 'batal')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint bintang_komitmen_tanpa_tautan check (
    nama !~* '(https?://|www\.|[<>])'
    and kontak !~* '(https?://|www\.|[<>])'
    and coalesce(domisili, '') !~* '(https?://|www\.|[<>])'
    and coalesce(catatan, '') !~* '(https?://|www\.|[<>])'
  )
);
create index if not exists bintang_komitmen_created_at_idx
  on public.bintang_komitmen (created_at desc, id desc);

drop trigger if exists bintang_komitmen_set_updated_at on public.bintang_komitmen;
create trigger bintang_komitmen_set_updated_at
  before update on public.bintang_komitmen
  for each row execute function public.set_updated_at();

-- 3) Batas spam formulir komitmen, sama seperti formulir konfirmasi donasi:
--    maksimal 10 kiriman per perangkat per 10 menit dan 120 kiriman per jam untuk seluruh situs.
--    Alamat IP hanya disimpan sebagai hash md5 dan dihapus otomatis setelah 1 hari.
create table if not exists public.bintang_komitmen_rate_log (
  id bigint generated always as identity primary key,
  client_key text not null,
  created_at timestamptz not null default now()
);
create index if not exists bintang_komitmen_rate_log_key_time_idx
  on public.bintang_komitmen_rate_log (client_key, created_at desc);
create index if not exists bintang_komitmen_rate_log_time_idx
  on public.bintang_komitmen_rate_log (created_at desc);
alter table public.bintang_komitmen_rate_log enable row level security;
revoke all on public.bintang_komitmen_rate_log from anon, authenticated;

create or replace function public.limit_bintang_komitmen()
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

  delete from public.bintang_komitmen_rate_log where created_at < now() - interval '1 day';

  select count(*) into v_recent_for_client
  from public.bintang_komitmen_rate_log
  where bintang_komitmen_rate_log.client_key = v_client_key
    and created_at > now() - interval '10 minutes';
  if v_recent_for_client >= 10 then
    raise exception 'Terlalu banyak formulir dari perangkat ini. Silakan coba lagi 10 menit lagi atau hubungi pengurus via WhatsApp.'
      using errcode = 'P0001';
  end if;

  select count(*) into v_recent_total
  from public.bintang_komitmen_rate_log
  where created_at > now() - interval '1 hour';
  if v_recent_total >= 120 then
    raise exception 'Formulir komitmen sedang ramai. Silakan sampaikan komitmen langsung via WhatsApp pengurus.'
      using errcode = 'P0001';
  end if;

  insert into public.bintang_komitmen_rate_log (client_key) values (v_client_key);
  return new;
end;
$$;

revoke all on function public.limit_bintang_komitmen() from public, anon, authenticated;

drop trigger if exists bintang_komitmen_limit on public.bintang_komitmen;
create trigger bintang_komitmen_limit
  before insert on public.bintang_komitmen
  for each row execute function public.limit_bintang_komitmen();

-- 4) Laporan berkala untuk donatur, tampil di halaman.
create table if not exists public.bintang_laporan (
  id bigint generated always as identity primary key,
  judul text not null check (char_length(btrim(judul)) between 3 and 150),
  periode text not null check (char_length(btrim(periode)) between 3 and 60),
  ringkasan text not null check (char_length(btrim(ringkasan)) between 10 and 2000),
  dana_masuk bigint check (dana_masuk is null or dana_masuk between 0 and 100000000000),
  dana_terpakai bigint check (dana_terpakai is null or dana_terpakai between 0 and 100000000000),
  tautan text check (tautan is null or tautan ~ '^https://[^\s<>"]+$' and char_length(tautan) <= 500),
  created_at timestamptz not null default now()
);
create index if not exists bintang_laporan_created_at_idx
  on public.bintang_laporan (created_at desc, id desc);

-- 5) Hak akses.
alter table public.bintang_settings enable row level security;
alter table public.bintang_komitmen enable row level security;
alter table public.bintang_laporan enable row level security;

drop policy if exists "Public can read bintang settings" on public.bintang_settings;
create policy "Public can read bintang settings"
  on public.bintang_settings for select to anon, authenticated
  using (true);
drop policy if exists "Admins can update bintang settings" on public.bintang_settings;
create policy "Admins can update bintang settings"
  on public.bintang_settings for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

drop policy if exists "Public can submit new bintang komitmen" on public.bintang_komitmen;
create policy "Public can submit new bintang komitmen"
  on public.bintang_komitmen for insert to anon, authenticated
  with check (status = 'baru');
drop policy if exists "Admins can view bintang komitmen" on public.bintang_komitmen;
create policy "Admins can view bintang komitmen"
  on public.bintang_komitmen for select to authenticated
  using ((select public.is_admin()));
drop policy if exists "Admins can update bintang komitmen" on public.bintang_komitmen;
create policy "Admins can update bintang komitmen"
  on public.bintang_komitmen for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

drop policy if exists "Public can read bintang laporan" on public.bintang_laporan;
create policy "Public can read bintang laporan"
  on public.bintang_laporan for select to anon, authenticated
  using (true);
drop policy if exists "Admins can add bintang laporan" on public.bintang_laporan;
create policy "Admins can add bintang laporan"
  on public.bintang_laporan for insert to authenticated
  with check ((select public.is_admin()));
drop policy if exists "Admins can delete bintang laporan" on public.bintang_laporan;
create policy "Admins can delete bintang laporan"
  on public.bintang_laporan for delete to authenticated
  using ((select public.is_admin()));

revoke all on public.bintang_settings, public.bintang_komitmen, public.bintang_laporan from anon, authenticated;

grant select on public.bintang_settings to anon, authenticated;
grant update (target_kursi, kursi_terdanai, santri_asuh, rekening_bank, rekening_nomor, rekening_atas_nama, proposal_url)
  on public.bintang_settings to authenticated;

grant insert (nama, kontak, domisili, skema, nominal, frekuensi, lama_komitmen, tampilkan_nama, catatan)
  on public.bintang_komitmen to anon, authenticated;
grant select on public.bintang_komitmen to authenticated;
grant update (status) on public.bintang_komitmen to authenticated;

grant select on public.bintang_laporan to anon, authenticated;
grant insert (judul, periode, ringkasan, dana_masuk, dana_terpakai, tautan)
  on public.bintang_laporan to authenticated;
grant delete on public.bintang_laporan to authenticated;

notify pgrst, 'reload schema';
commit;
