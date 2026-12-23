// HANYA UNTUK UJI TAMPILAN: data tiruan, tidak terhubung ke Supabase.
window.SUPABASE_URL = "https://uji.supabase.co"; window.SUPABASE_ANON_KEY = "uji";
(function(){
  const data = {
    bintang_settings: { target_kursi: 30, kursi_terdanai: 12, santri_asuh: 0, rekening_bank: "Bank Syariah Indonesia (BSI)", rekening_nomor: "7218572957", rekening_atas_nama: "Pesantren Peradaban Assalam", proposal_url: null, updated_at: "2026-12-23T09:00:00Z" },
    bintang_laporan: [{ id: 1, judul: "Contoh laporan (uji tampilan)", periode: "Juli–Desember 2027", ringkasan: "Ini contoh tampilan laporan untuk uji.", dana_masuk: 4500000, dana_terpakai: 3000000, tautan: null }],
    bintang_komitmen: [{ id: 1, nama: "Contoh Donatur", kontak: "081200000000", domisili: "Tasikmalaya", skema: "penuh", nominal: 750000, frekuensi: "bulanan", lama_komitmen: "12", tampilkan_nama: false, catatan: "Contoh catatan", status: "aktif", created_at: "2026-12-23T09:00:00Z" }],
    donations: [], admins: { user_id: "u" },
    site_content: { transparency_message: "Pesan uji tampilan untuk pengurus yayasan.", whatsapp_number: "6285210738001" },
  };
  function q(table){ const res = () => Promise.resolve({ data: Array.isArray(data[table]) ? data[table] : (data[table] ? data[table] : []), error: null });
    const b = { select(){return b}, eq(){return b}, order(){return b}, limit(){return b}, maybeSingle: res, single: res, then(r,j){ return res().then(r,j); },
      insert(){ window.__uji_insert = (window.__uji_insert||0)+1; return Promise.resolve({ error: null }); } }; return b; }
  window.supabase = { createClient: () => ({ from: q, rpc: () => Promise.resolve({ data: [{ total: 0, pending: 0, confirmed: 0, rejected: 0, confirmed_amount: 0 }], error: null }), auth: { getSession: () => Promise.resolve({ data: { session: { user: { id: "u" } } }, error: null }), signOut: () => Promise.resolve({}) } }) };
})();
