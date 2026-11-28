-- Berkas tugas di Supabase Storage.
--
-- Bucket privat `tugas`, maks. 10 MB per berkas. Jalur berkas:
--   {tugas_id}/{user_id}/{waktu}_{nama_berkas}
-- Mahasiswa hanya bisa mengunggah dan menghapus berkas di foldernya sendiri,
-- untuk tugas kelasnya, sebelum tenggat. Pemilik berkas dan pengelola
-- (admin kelas/dosen) di kelas yang sama bisa membacanya.
--
-- Kolom pengumpulan.drive_file_id kini berisi jalur berkas Storage dan
-- drive_url dikosongkan; nama kolom dipertahankan agar data lama tetap terbaca.


insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'tugas',
  'tugas',
  false,
  10485760,
  array[
    'application/pdf',
    'application/zip',
    'application/x-zip-compressed',
    'application/vnd.rar',
    'application/x-rar-compressed',
    'application/x-7z-compressed',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-powerpoint',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'text/plain',
    'image/jpeg',
    'image/png'
  ]
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;


-- Tugas dari jalur berkas, atau null bila jalurnya tidak sesuai format.
create or replace function public.tugas_dari_berkas(p_nama text)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_nama ~ '^[0-9]+/[0-9]+/[^/]+$'
      then split_part(p_nama, '/', 1)::bigint
  end
$$;

create or replace function public.pemilik_berkas(p_nama text)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case
    when p_nama ~ '^[0-9]+/[0-9]+/[^/]+$'
      then split_part(p_nama, '/', 2)::bigint
  end
$$;

-- Boleh mengunggah atau menghapus: berkas di folder sendiri, untuk tugas di
-- kelas sendiri, dan tenggatnya belum lewat.
create or replace function public.boleh_ubah_berkas_tugas(p_nama text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    public.pemilik_berkas(p_nama) = public.pengguna_saya_id()
    and exists (
      select 1
      from public.tugas t
      join public.mata_kuliah m on m.id = t.mata_kuliah_id
      where t.id = public.tugas_dari_berkas(p_nama)
        and m.kelas_id = public.kelas_saya_id()
        and now() < t.tenggat
    ),
    false
  )
$$;

-- Boleh membaca: pemilik berkas, atau pengelola di kelas tugas tersebut.
create or replace function public.boleh_baca_berkas_tugas(p_nama text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    public.pemilik_berkas(p_nama) = public.pengguna_saya_id()
    or (
      public.boleh_kelola()
      and exists (
        select 1
        from public.tugas t
        join public.mata_kuliah m on m.id = t.mata_kuliah_id
        where t.id = public.tugas_dari_berkas(p_nama)
          and m.kelas_id = public.kelas_saya_id()
      )
    ),
    false
  )
$$;

revoke execute on function
  public.tugas_dari_berkas(text),
  public.pemilik_berkas(text),
  public.boleh_ubah_berkas_tugas(text),
  public.boleh_baca_berkas_tugas(text)
from public, anon;
grant execute on function
  public.tugas_dari_berkas(text),
  public.pemilik_berkas(text),
  public.boleh_ubah_berkas_tugas(text),
  public.boleh_baca_berkas_tugas(text)
to authenticated;


drop policy if exists "berkas tugas: dibaca pemilik atau pengelola" on storage.objects;
drop policy if exists "berkas tugas: diunggah pemilik sebelum tenggat" on storage.objects;
drop policy if exists "berkas tugas: dihapus pemilik sebelum tenggat" on storage.objects;

create policy "berkas tugas: dibaca pemilik atau pengelola"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'tugas'
    and (select public.boleh_baca_berkas_tugas(name))
  );

create policy "berkas tugas: diunggah pemilik sebelum tenggat"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'tugas'
    and (select public.boleh_ubah_berkas_tugas(name))
  );

create policy "berkas tugas: dihapus pemilik sebelum tenggat"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'tugas'
    and (select public.boleh_ubah_berkas_tugas(name))
  );
