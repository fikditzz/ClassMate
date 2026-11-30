-- Perbaikan uang kas.
--
-- 1. ringkasan_kas(): "masuk/keluar bulan ini" sebelumnya menjumlahkan semua
--    transaksi sejak awal bulan TANPA batas akhir, sehingga transaksi
--    bertanggal bulan depan ikut terhitung. Sekarang dibatasi ke bulan
--    berjalan (WITA) saja.
-- 2. riwayat_kas_kelas(): transaksi di tanggal yang sama diurutkan dari
--    yang terakhir dicatat (kolom dibuat_pada), bukan dari id sebagai teks
--    (teks menaruh "10" sebelum "9").
--
-- `create or replace` mempertahankan hak eksekusi yang sudah diatur.


create or replace function public.ringkasan_kas()
returns json
language sql
stable
security definer
set search_path = ''
as $$
  with kas as (
    select t.jenis::text as jenis, t.jumlah::bigint as jumlah,
           t.tanggal::date as tanggal
    from public.kas_transaksi t
    where t.kelas_id = public.kelas_saya_id()
  ),
  bulan as (
    select awal, (awal + interval '1 month')::date as akhir
    from (
      select date_trunc('month', now() at time zone 'Asia/Makassar')::date
        as awal
    ) x
  ),
  aturan as (
    select c.iuran_nominal, c.iuran_mulai
    from public.kelas c
    where c.id = public.kelas_saya_id()
  )
  select json_build_object(
    'saldo', coalesce(sum(
      case when k.jenis = 'pengeluaran' then -k.jumlah else k.jumlah end
    ), 0),
    'masuk_bulan_ini', coalesce(sum(k.jumlah) filter (
      where k.jenis <> 'pengeluaran'
        and k.tanggal >= b.awal and k.tanggal < b.akhir
    ), 0),
    'keluar_bulan_ini', coalesce(sum(k.jumlah) filter (
      where k.jenis = 'pengeluaran'
        and k.tanggal >= b.awal and k.tanggal < b.akhir
    ), 0),
    'iuran_nominal', (select a.iuran_nominal from aturan a),
    'iuran_mulai', (select a.iuran_mulai from aturan a)
  )
  from bulan b
  left join kas k on true
$$;

create or replace function public.riwayat_kas_kelas()
returns table (
  id text,
  jenis text,
  jumlah bigint,
  tanggal date,
  keterangan text,
  user_id bigint,
  nama_anggota text,
  jumlah_anggota integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select r.id, r.jenis, r.jumlah, r.tanggal, r.keterangan, r.user_id,
         r.nama_anggota, r.jumlah_anggota
  from (
    select t.id::text as id, t.dibuat_pada as urut, t.jenis::text as jenis,
           t.jumlah::bigint as jumlah, t.tanggal::date as tanggal,
           t.keterangan::text as keterangan, t.user_id,
           u.nama::text as nama_anggota, 0 as jumlah_anggota
    from public.kas_transaksi t
    left join public.users u on u.id = t.user_id
    where t.kelas_id = public.kelas_saya_id()
      and (public.is_admin() or t.jenis <> 'iuran')
    union all
    select null, null::timestamptz, 'iuran', sum(t.jumlah)::bigint, t.tanggal::date,
           'Iuran kas', null, null, count(t.jumlah)::integer
    from public.kas_transaksi t
    where t.kelas_id = public.kelas_saya_id()
      and not public.is_admin()
      and t.jenis = 'iuran'
    group by t.tanggal::date
  ) r
  order by r.tanggal desc, r.urut desc nulls last
$$;
