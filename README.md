# Yayasan Pesantren Peradaban Assalam

Situs menggunakan Supabase untuk menyimpan konfirmasi infaq/wakaf, login pengurus, rekap donasi, dan konten publik. Konfirmasi hanya mencatat niat penyaluran; sistem **tidak memproses atau memverifikasi pembayaran otomatis**.

## Menyiapkan proyek Supabase Free

1. Buat proyek baru di [Supabase](https://supabase.com/). Simpan kata sandi database dengan aman.
2. Buka **SQL Editor** pada dashboard Supabase, lalu jalankan seluruh isi `supabase/schema.sql`.
   Untuk proyek yang sudah menjalankan skema sebelumnya, jalankan juga `supabase/migrations/20261218154500_separate_infaq_wakaf.sql` agar kolom jenis dana ditambahkan dan konfirmasi lama diklasifikasikan berdasarkan programnya.
3. Buka **Authentication → Users** dan buat akun email/password untuk pengurus. Nonaktifkan pendaftaran publik (signups) pada pengaturan Authentication setelah akun pengurus dibuat.
4. Di SQL Editor, berikan akses admin ke email pengurus tersebut dengan mengganti alamat email berikut:

   ```sql
   insert into public.admins (user_id)
   select id from auth.users where email = 'admin@example.com'
   on conflict (user_id) do nothing;
   ```

5. Buka **Project Settings → API**. Salin Project URL dan **publishable key** (atau legacy `anon` key) ke `public/supabase-config.js`:

   ```js
   window.SUPABASE_URL = "https://PROJECT_REF.supabase.co";
   window.SUPABASE_ANON_KEY = "sb_publishable_...";
   ```

   Key publishable/anon memang digunakan di browser. **Jangan pernah** memasukkan `service_role` atau secret key ke file frontend.
6. Untuk menjalankan lokal, gunakan `npm install` lalu `npm run dev`, dan buka alamat yang ditampilkan Vite. Untuk menerbitkan, jalankan `npm run build`, lalu deploy isi folder `dist` ke layanan hosting statis. `index.html` adalah halaman utama dan panel pengurus tersedia di `/admin.html`. Hosting statis gratis dapat digunakan terpisah dari Supabase.
7. Uji pengiriman konfirmasi, lalu masuk panel admin dan verifikasi bahwa data tampil. Tandai donasi terkonfirmasi hanya setelah memeriksa mutasi rekening.

## Batas spam formulir konfirmasi (wajib dijalankan sekali)

Proyek yang sudah berjalan perlu menjalankan `supabase/migrations/20261218200000_batas_spam_konfirmasi.sql`:

1. Buka dashboard Supabase → **SQL Editor** → **New query**.
2. Salin seluruh isi file tersebut, tempel, lalu klik **Run**. Aman dijalankan ulang.
3. Hasilnya: maksimal 10 konfirmasi per perangkat per 10 menit dan 120 konfirmasi per jam untuk seluruh situs, nominal Rp1.000 s.d. Rp1.000.000.000, serta nama donatur tanpa tautan. Alamat IP hanya disimpan sebagai hash dan dihapus otomatis setelah 1 hari. Konfirmasi lama tidak diubah.

Proyek baru cukup menjalankan `supabase/schema.sql`, yang sudah memuat aturan yang sama.

## Tampilan dan pustaka

- Tailwind CSS dibangun oleh Vite saat `npm run build` (konfigurasi di `tailwind.config.js`), bukan lagi dimuat dari CDN.
- Pustaka Supabase disimpan di `public/vendor/supabase-js-2.120.1.js` (salinan resmi dari paket npm `@supabase/supabase-js` versi 2.120.1), sehingga versinya terkunci dan tidak bergantung pada CDN.

## Menerbitkan ke GitHub Pages

Repository `ruslanudin/yayasanppa` sudah disiapkan untuk GitHub Pages sebagai project site:

1. Unggah kode proyek ke branch `main`.
2. Di GitHub, buka **Settings → Pages**, lalu pilih **GitHub Actions** sebagai sumber deployment.
3. Workflow `.github/workflows/deploy.yml` akan membangun situs dan menerbitkan isi folder `dist` setiap ada push ke `main`.
4. Setelah workflow berhasil, situs tersedia di `https://ruslanudin.github.io/yayasanppa/`; panel pengurus berada di `/admin.html`.

Vite menggunakan base path `/yayasanppa/` hanya di GitHub Actions agar aset di Pages dimuat dengan benar, sementara server lokal tetap memakai `/`. Jika nama repository atau domain berubah, perbarui base path di `vite.config.mjs` serta URL Open Graph di bagian `<head>` `index.html`.

## Fitur panel admin

- Login memakai Supabase Auth; hak akses ditentukan oleh tabel `public.admins`.
- Melihat jumlah konfirmasi berdasarkan status, total nominal yang telah diverifikasi, dan 100 konfirmasi terbaru.
- Mengubah status donasi serta memperbarui pesan keterbukaan dan nomor WhatsApp.
- Memisahkan pencatatan infaq dan wakaf serta program penyalurannya.
- Row Level Security membatasi insert publik ke konfirmasi berstatus `pending`; data donatur hanya bisa dibaca oleh admin.

## Catatan deployment

`public/supabase-config.js` sudah diisi dengan Project URL dan publishable key yang diberikan. File tersebut hanya boleh memuat informasi publik, bukan secret Supabase. Untuk wakaf uang, pastikan kanal penerimaan, nazhir, ikrar, dan bukti wakaf telah diverifikasi sebelum mengarahkan wakif ke rekening.
