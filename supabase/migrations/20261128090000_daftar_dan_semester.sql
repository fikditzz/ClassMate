-- Pendaftaran akun mandiri (disetujui admin kelas) dan pengelolaan semester.
--
-- Pendaftaran:
--   Aplikasi memanggil auth.signUp dengan metadata {daftar, nama, nim,
--   kelas_id}. Trigger di auth.users mencatatnya di tabel `pendaftaran`
--   berstatus 'menunggu'. Akun belum bisa melihat data apa pun karena belum
--   ada di tabel `users`. Admin kelas menyetujui (baris `users` dibuat) atau
--   menolak lewat fungsi di bawah.
--
-- Semester:
--   Tiap kelas punya daftar semester dengan tepat satu yang aktif. Mata
--   kuliah terikat ke satu semester, jadi jadwal, sesi, dan tugas ikut
--   semesternya. Aplikasi menampilkan semester aktif; admin bisa membuka
--   semester lama sebagai arsip.


-- 1. Pendaftaran ---------------------------------------------------------------

create table if not exists public.pendaftaran (
  id bigint generated always as identity primary key,
  auth_id uuid not null unique references auth.users (id) on delete cascade,
  email text not null,
  nama varchar(100) not null,
  nim varchar(30) not null,
  kelas_id bigint not null references public.kelas (id) on delete cascade,
  status varchar(10) not null default 'menunggu'
    check (status in ('menunggu', 'ditolak')),
  dibuat_pada timestamptz not null default now()
);

create index if not exists pendaftaran_kelas_status_idx
  on public.pendaftaran (kelas_id, status);

-- Hanya lewat fungsi di bawah; tidak ada akses tabel langsung.
alter table public.pendaftaran enable row level security;
revoke all on public.pendaftaran from anon, authenticated;

-- Kelas yang bisa dipilih di formulir daftar (sebelum login).
create or replace function public.daftar_kelas_publik()
returns table (id bigint, nama text)
language sql
stable
security definer
set search_path = ''
as $$
  select k.id, concat_ws(' ', k.nama_kelas, k.angkatan::text)
  from public.kelas k
  order by k.nama_kelas, k.angkatan
$$;

-- Mencatat pendaftaran dari metadata akun baru. Akun yang dibuat admin
-- (Edge Function kelola-akun) tidak membawa penanda `daftar`, jadi diabaikan.
create or replace function public.catat_pendaftaran()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  m jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_kelas bigint;
begin
  if coalesce(m ->> 'daftar', '') <> 'true' or new.email is null then
    return new;
  end if;
  -- Email yang sudah terdaftar di kelas tidak perlu disetujui lagi.
  if exists (
    select 1 from public.users u where lower(u.email_google) = lower(new.email)
  ) then
    return new;
  end if;
  begin
    v_kelas := (m ->> 'kelas_id')::bigint;
  exception when others then
    return new;
  end;
  if not exists (select 1 from public.kelas k where k.id = v_kelas) then
    return new;
  end if;
  insert into public.pendaftaran (auth_id, email, nama, nim, kelas_id)
  values (
    new.id,
    lower(new.email),
    left(coalesce(nullif(trim(m ->> 'nama'), ''), split_part(new.email, '@', 1)), 100),
    left(coalesce(nullif(trim(m ->> 'nim'), ''), '-'), 30),
    v_kelas
  )
  on conflict (auth_id) do nothing;
  return new;
end;
$$;

drop trigger if exists catat_pendaftaran on auth.users;
create trigger catat_pendaftaran
  after insert on auth.users
  for each row execute function public.catat_pendaftaran();

-- Status pendaftaran akun yang sedang login: 'menunggu', 'ditolak', atau
-- null bila tidak ada pendaftaran.
create or replace function public.status_pendaftaran_saya()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select p.status from public.pendaftaran p where p.auth_id = auth.uid()
$$;

-- Pendaftaran di kelas admin yang login (yang menunggu lebih dulu).
create or replace function public.daftar_pendaftaran()
returns table (
  id bigint,
  nama text,
  nim text,
  email text,
  status text,
  dibuat_pada timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.nama::text, p.nim::text, p.email, p.status::text, p.dibuat_pada
  from public.pendaftaran p
  where public.is_admin() and p.kelas_id = public.kelas_saya_id()
  order by p.status = 'ditolak', p.dibuat_pada
$$;

-- Menyetujui: membuat baris users (NIM menjadi username) lalu menghapus
-- pendaftarannya.
create or replace function public.setujui_pendaftaran(
  p_id bigint,
  p_peran text default 'mahasiswa'
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.pendaftaran;
begin
  if not public.is_admin() then
    raise exception 'Hanya admin kelas yang bisa menyetujui pendaftaran.'
      using errcode = '42501';
  end if;
  if p_peran not in ('mahasiswa', 'admin', 'dosen') then
    raise exception 'Peran tidak dikenal.' using errcode = '22023';
  end if;
  select * into p from public.pendaftaran
  where id = p_id and kelas_id = public.kelas_saya_id();
  if not found then
    raise exception 'Pendaftaran tidak ditemukan.' using errcode = 'P0002';
  end if;
  insert into public.users (nama, username, email_google, peran, kelas_id)
  values (p.nama, p.nim, p.email, p_peran, p.kelas_id);
  delete from public.pendaftaran where id = p.id;
end;
$$;

create or replace function public.tolak_pendaftaran(p_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Hanya admin kelas yang bisa menolak pendaftaran.'
      using errcode = '42501';
  end if;
  update public.pendaftaran set status = 'ditolak'
  where id = p_id and kelas_id = public.kelas_saya_id();
end;
$$;


-- 2. Semester ------------------------------------------------------------------

create table if not exists public.semester (
  id bigint generated always as identity primary key,
  kelas_id bigint not null default public.kelas_saya_id()
    references public.kelas (id) on delete cascade,
  jenis varchar(6) not null check (jenis in ('ganjil', 'genap')),
  tahun_awal integer not null check (tahun_awal between 2000 and 2100),
  mulai date,
  selesai date,
  aktif boolean not null default false,
  dibuat_pada timestamptz not null default now(),
  unique (kelas_id, jenis, tahun_awal),
  check (selesai is null or mulai is null or selesai > mulai)
);

-- Tepat satu semester aktif per kelas.
create unique index if not exists semester_satu_aktif_per_kelas
  on public.semester (kelas_id) where aktif;

alter table public.semester enable row level security;
revoke all on public.semester from anon;
revoke truncate, references, trigger on public.semester from authenticated;

drop policy if exists "semester: dibaca anggota kelas" on public.semester;
drop policy if exists "semester: ditambah admin" on public.semester;
drop policy if exists "semester: diubah admin" on public.semester;
drop policy if exists "semester: dihapus admin" on public.semester;

create policy "semester: dibaca anggota kelas"
  on public.semester for select to authenticated
  using (kelas_id = (select public.kelas_saya_id()));
create policy "semester: ditambah admin"
  on public.semester for insert to authenticated
  with check (
    (select public.is_admin()) and kelas_id = (select public.kelas_saya_id())
  );
create policy "semester: diubah admin"
  on public.semester for update to authenticated
  using (
    (select public.is_admin()) and kelas_id = (select public.kelas_saya_id())
  )
  with check (
    (select public.is_admin()) and kelas_id = (select public.kelas_saya_id())
  );
create policy "semester: dihapus admin"
  on public.semester for delete to authenticated
  using (
    (select public.is_admin()) and kelas_id = (select public.kelas_saya_id())
  );

-- Mengaktifkan satu semester dan menonaktifkan yang lain di kelas yang sama.
create or replace function public.aktifkan_semester(p_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_kelas bigint := public.kelas_saya_id();
begin
  if not public.is_admin() then
    raise exception 'Hanya admin kelas yang bisa mengganti semester aktif.'
      using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.semester where id = p_id and kelas_id = v_kelas
  ) then
    raise exception 'Semester tidak ditemukan.' using errcode = 'P0002';
  end if;
  update public.semester set aktif = false
  where kelas_id = v_kelas and aktif and id <> p_id;
  update public.semester set aktif = true where id = p_id;
end;
$$;

-- Mata kuliah terikat ke semester; baru otomatis masuk semester aktif.
alter table public.mata_kuliah
  add column if not exists semester_id bigint
    references public.semester (id) on delete set null;

create index if not exists mata_kuliah_semester_id_idx
  on public.mata_kuliah (semester_id);

create or replace function public.isi_semester_mata_kuliah()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.semester_id is null then
    select s.id into new.semester_id from public.semester s
    where s.kelas_id = new.kelas_id and s.aktif;
  end if;
  return new;
end;
$$;

drop trigger if exists isi_semester_mata_kuliah on public.mata_kuliah;
create trigger isi_semester_mata_kuliah
  before insert on public.mata_kuliah
  for each row execute function public.isi_semester_mata_kuliah();

-- Nama mata kuliah cukup unik per semester (mata kuliah yang sama boleh
-- muncul lagi di semester lain).
do $$
declare
  c record;
begin
  for c in
    select conname from pg_constraint
    where conrelid = 'public.mata_kuliah'::regclass
      and contype = 'u'
      and pg_get_constraintdef(oid) ilike '%nama%'
      and pg_get_constraintdef(oid) not ilike '%semester_id%'
  loop
    execute format('alter table public.mata_kuliah drop constraint %I', c.conname);
  end loop;
end;
$$;

create unique index if not exists mata_kuliah_semester_nama_key
  on public.mata_kuliah (semester_id, nama);

-- Data lama: tiap kelas mendapat semester Ganjil 2026/2027 yang aktif, dan
-- mata kuliah yang sudah ada dimasukkan ke sana.
insert into public.semester (kelas_id, jenis, tahun_awal, mulai, selesai, aktif)
select k.id, 'ganjil', 2026, date '2026-08-17', date '2027-01-31', true
from public.kelas k
where not exists (select 1 from public.semester s where s.kelas_id = k.id);

update public.mata_kuliah m
set semester_id = s.id
from public.semester s
where m.semester_id is null and s.kelas_id = m.kelas_id and s.aktif;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public' and tablename = 'semester'
  ) then
    alter publication supabase_realtime add table public.semester;
  end if;
end;
$$;


-- 3. Hak eksekusi --------------------------------------------------------------

revoke execute on function
  public.daftar_kelas_publik(),
  public.catat_pendaftaran(),
  public.status_pendaftaran_saya(),
  public.daftar_pendaftaran(),
  public.setujui_pendaftaran(bigint, text),
  public.tolak_pendaftaran(bigint),
  public.aktifkan_semester(bigint),
  public.isi_semester_mata_kuliah()
from public, anon;

grant execute on function public.daftar_kelas_publik() to anon, authenticated;
grant execute on function
  public.status_pendaftaran_saya(),
  public.daftar_pendaftaran(),
  public.setujui_pendaftaran(bigint, text),
  public.tolak_pendaftaran(bigint),
  public.aktifkan_semester(bigint)
to authenticated;
