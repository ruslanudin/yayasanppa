begin;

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

grant insert (instrument) on public.donations to anon, authenticated;

notify pgrst, 'reload schema';
commit;
