-- tabel utama dan trigger user

create extension if not exists pgcrypto;
create extension if not exists pg_net;

create table if not exists public.users (
  id         uuid primary key references auth.users(id) on delete cascade,
  nama       text        not null,
  email      text        not null,
  role       text        not null default 'pelanggan'
             check (role in ('admin','agen','pelanggan')),
  no_hp      text,
  nik_hash   text,
  nik_last4  text,
  created_at timestamptz not null default now()
);

alter table public.users add column if not exists no_hp     text;
alter table public.users add column if not exists nik_hash  text;
alter table public.users add column if not exists nik_last4 text;

create unique index if not exists uq_users_no_hp
  on public.users (no_hp) where no_hp is not null;
create unique index if not exists uq_users_nik_hash
  on public.users (nik_hash) where nik_hash is not null;

create table if not exists public.agen_pangkalan (
  id             uuid primary key default gen_random_uuid(),
  agen_user_id   uuid unique references public.users(id) on delete set null,
  nama_pangkalan text             not null,
  alamat         text             not null,
  status_aktif   boolean          not null default true,
  latitude       double precision,
  longitude      double precision,
  foto_path      text,
  created_at     timestamptz      not null default now()
);

alter table public.agen_pangkalan add column if not exists latitude  double precision;
alter table public.agen_pangkalan add column if not exists longitude double precision;
alter table public.agen_pangkalan add column if not exists foto_path text;

alter table public.agen_pangkalan drop constraint if exists chk_pangkalan_koordinat;
alter table public.agen_pangkalan add constraint chk_pangkalan_koordinat check (
  (latitude is null and longitude is null)
  or (latitude is not null and longitude is not null
      and latitude  between -90  and 90
      and longitude between -180 and 180)
);

create table if not exists public.follow_agen (
  id           uuid primary key default gen_random_uuid(),
  pelanggan_id uuid not null references public.users(id) on delete cascade,
  agen_id      uuid not null references public.agen_pangkalan(id) on delete cascade,
  created_at   timestamptz not null default now(),
  unique (pelanggan_id, agen_id)
);

create table if not exists public.batch_pengiriman (
  id                    uuid primary key default gen_random_uuid(),
  agen_id               uuid not null references public.agen_pangkalan(id) on delete cascade,
  kode_batch            text not null,
  stok_awal             integer not null check (stok_awal > 0),
  terjual_online        integer not null default 0 check (terjual_online >= 0),
  terjual_offline       integer not null default 0 check (terjual_offline >= 0),
  retur_penyalur        integer not null default 0 check (retur_penyalur >= 0),
  tabung_kosong_kembali integer not null default 0 check (tabung_kosong_kembali >= 0),
  tabung_rusak          integer not null default 0 check (tabung_rusak >= 0),
  selisih               integer not null default 0,
  tanggal_datang        timestamptz not null default now(),
  batas_akhir           timestamptz not null,
  status                text not null default 'aktif'
                        check (status in ('aktif','selesai','perlu_audit')),
  catatan_retur         text,
  foto_bukti_path       text,
  ditutup_at            timestamptz,
  created_at            timestamptz not null default now()
);

create table if not exists public.distribusi_gas (
  id                uuid primary key default gen_random_uuid(),
  agen_id           uuid not null references public.agen_pangkalan(id) on delete cascade,
  batch_id          uuid references public.batch_pengiriman(id) on delete set null,
  waktu_bagikan     timestamptz not null default now(),
  stok_awal         integer not null check (stok_awal > 0),
  stok_sisa         integer not null check (stok_sisa >= 0),
  kuota_online      integer,
  kuota_offline     integer not null default 0,
  stok_offline_sisa integer not null default 0,
  offline_counter   integer not null default 0,
  status            text    not null default 'dijadwalkan'
                    check (status in ('dijadwalkan','dibuka','habis','selesai')),
  kode_counter      integer not null default 0,
  created_at        timestamptz not null default now(),
  check (stok_sisa <= stok_awal)
);

alter table public.distribusi_gas add column if not exists batch_id          uuid references public.batch_pengiriman(id) on delete set null;
alter table public.distribusi_gas add column if not exists kuota_online      integer;
alter table public.distribusi_gas add column if not exists kuota_offline     integer not null default 0;
alter table public.distribusi_gas add column if not exists stok_offline_sisa integer not null default 0;
alter table public.distribusi_gas add column if not exists offline_counter   integer not null default 0;

update public.distribusi_gas
   set kuota_online = coalesce(kuota_online, stok_awal - kuota_offline)
 where kuota_online is null;

create table if not exists public.pesanan_otw (
  id             uuid primary key default gen_random_uuid(),
  distribusi_id  uuid not null references public.distribusi_gas(id) on delete cascade,
  pelanggan_id   uuid references public.users(id) on delete cascade,
  nama_pelanggan text not null,
  kode_booking   text not null,
  jumlah         integer not null default 1 check (jumlah = 1),
  status         text not null default 'sedang_otw'
                 check (status in ('sedang_otw','sudah_diambil','dibatalkan','kedaluwarsa')),
  jalur          text not null default 'online' check (jalur in ('online','offline')),
  alasan_offline text,
  nik_hash       text,
  nik_last4      text,
  device_id      text,
  tanggal_wib    date not null default ((now() at time zone 'Asia/Jakarta')::date),
  kedaluwarsa_at timestamptz not null default (now() + interval '30 minutes'),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (distribusi_id, kode_booking)
);

alter table public.pesanan_otw alter column pelanggan_id drop not null;
alter table public.pesanan_otw drop constraint if exists pesanan_otw_distribusi_id_pelanggan_id_key;
alter table public.pesanan_otw drop constraint if exists pesanan_otw_status_check;
alter table public.pesanan_otw add constraint pesanan_otw_status_check
  check (status in ('sedang_otw','sudah_diambil','dibatalkan','kedaluwarsa'));

alter table public.pesanan_otw add column if not exists kedaluwarsa_at timestamptz not null default (now() + interval '30 minutes');
alter table public.pesanan_otw add column if not exists jalur          text not null default 'online' check (jalur in ('online','offline'));
alter table public.pesanan_otw add column if not exists alasan_offline text;
alter table public.pesanan_otw add column if not exists nik_hash       text;
alter table public.pesanan_otw add column if not exists nik_last4      text;
alter table public.pesanan_otw add column if not exists device_id      text;
alter table public.pesanan_otw add column if not exists tanggal_wib    date not null default ((now() at time zone 'Asia/Jakarta')::date);

create table if not exists public.jadwal_pangkalan (
  id          uuid primary key default gen_random_uuid(),
  agen_id     uuid not null references public.agen_pangkalan(id) on delete cascade,
  hari        smallint not null check (hari between 1 and 7),
  jam_mulai   time not null,
  jam_selesai time not null,
  catatan     text,
  created_at  timestamptz not null default now(),
  check (jam_selesai > jam_mulai)
);

create table if not exists public.laporan_penyimpangan (
  id            uuid primary key default gen_random_uuid(),
  agen_id       uuid not null references public.agen_pangkalan(id) on delete cascade,
  pelapor_id    uuid not null references public.users(id) on delete cascade,
  kategori      text not null check (kategori in ('jual_ke_toko','harga_di_atas_het','tutup_saat_jadwal','lainnya')),
  deskripsi     text not null,
  status        text not null default 'baru' check (status in ('baru','ditinjau','selesai')),
  catatan_admin text,
  created_at    timestamptz not null default now()
);

create table if not exists public.log_audit (
  id         uuid primary key default gen_random_uuid(),
  actor_id   uuid,
  aksi       text not null,
  entitas    text not null,
  entitas_id uuid,
  detail     jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_follow_agen_pelanggan on public.follow_agen(pelanggan_id);
create index if not exists idx_follow_agen_agen      on public.follow_agen(agen_id);
create index if not exists idx_batch_agen            on public.batch_pengiriman(agen_id, created_at desc);
create index if not exists idx_distribusi_agen       on public.distribusi_gas(agen_id, created_at desc);
create index if not exists idx_pesanan_distribusi    on public.pesanan_otw(distribusi_id, created_at);
create index if not exists idx_pesanan_pelanggan     on public.pesanan_otw(pelanggan_id, created_at desc);
create index if not exists idx_jadwal_agen           on public.jadwal_pangkalan(agen_id, hari, jam_mulai);

create unique index if not exists uq_distribusi_aktif_per_agen
  on public.distribusi_gas(agen_id)
  where status in ('dijadwalkan','dibuka','habis');

create index if not exists idx_pesanan_tgl_nik
  on public.pesanan_otw (tanggal_wib, nik_hash)
  where nik_hash is not null and status in ('sedang_otw','sudah_diambil');

create index if not exists idx_pesanan_tgl_device
  on public.pesanan_otw (tanggal_wib, device_id)
  where device_id is not null and status in ('sedang_otw','sudah_diambil');

create or replace function public.get_my_role()
returns text
language sql stable security definer
set search_path = public
as $$
  select role from public.users where id = auth.uid();
$$;

create or replace function public.get_my_pangkalan_id()
returns uuid
language sql stable security definer
set search_path = public
as $$
  select id from public.agen_pangkalan where agen_user_id = auth.uid() limit 1;
$$;

create or replace function public.is_my_distribusi(p_distribusi_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.distribusi_gas d
    join public.agen_pangkalan p on p.id = d.agen_id
    where d.id = p_distribusi_id and p.agen_user_id = auth.uid()
  );
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  insert into public.users (id, nama, email, role, nik_hash, nik_last4)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data->>'nama'), ''), split_part(new.email, '@', 1)),
    new.email,
    'pelanggan',
    nullif(trim(new.raw_user_meta_data->>'nik_hash'), ''),
    nullif(left(regexp_replace(coalesce(new.raw_user_meta_data->>'nik_last4', ''), '\D', '', 'g'), 4), '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.guard_user_update()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  if auth.uid() is not null and public.get_my_role() is distinct from 'admin' then
    if new.role  is distinct from old.role
       or new.id    is distinct from old.id
       or new.email is distinct from old.email then
      raise exception 'Anda tidak berhak mengubah role, id, atau email';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_guard_user_update on public.users;
create trigger trg_guard_user_update
  before update on public.users
  for each row execute function public.guard_user_update();

-- rls

alter table public.users                enable row level security;
alter table public.agen_pangkalan       enable row level security;
alter table public.follow_agen          enable row level security;
alter table public.batch_pengiriman     enable row level security;
alter table public.distribusi_gas       enable row level security;
alter table public.pesanan_otw          enable row level security;
alter table public.jadwal_pangkalan     enable row level security;
alter table public.laporan_penyimpangan enable row level security;
alter table public.log_audit            enable row level security;

drop policy if exists users_select       on public.users;
drop policy if exists users_update_self  on public.users;
drop policy if exists users_update_admin on public.users;
create policy users_select on public.users for select to authenticated
  using (id = auth.uid() or public.get_my_role() = 'admin');
create policy users_update_self on public.users for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());
create policy users_update_admin on public.users for update to authenticated
  using (public.get_my_role() = 'admin') with check (public.get_my_role() = 'admin');

drop policy if exists pangkalan_select    on public.agen_pangkalan;
drop policy if exists pangkalan_admin_all on public.agen_pangkalan;
create policy pangkalan_select on public.agen_pangkalan for select to authenticated
  using (status_aktif or agen_user_id = auth.uid() or public.get_my_role() = 'admin');
create policy pangkalan_admin_all on public.agen_pangkalan for all to authenticated
  using (public.get_my_role() = 'admin') with check (public.get_my_role() = 'admin');

drop policy if exists follow_select on public.follow_agen;
drop policy if exists follow_insert on public.follow_agen;
drop policy if exists follow_delete on public.follow_agen;
create policy follow_select on public.follow_agen for select to authenticated
  using (pelanggan_id = auth.uid());
create policy follow_insert on public.follow_agen for insert to authenticated
  with check (
    pelanggan_id = auth.uid()
    and public.get_my_role() = 'pelanggan'
    and exists (select 1 from public.agen_pangkalan p where p.id = agen_id and p.status_aktif)
  );
create policy follow_delete on public.follow_agen for delete to authenticated
  using (pelanggan_id = auth.uid());

drop policy if exists batch_select on public.batch_pengiriman;
create policy batch_select on public.batch_pengiriman for select to authenticated
  using (public.get_my_role() = 'admin' or agen_id = public.get_my_pangkalan_id());

drop policy if exists distribusi_select on public.distribusi_gas;
create policy distribusi_select on public.distribusi_gas for select to authenticated
  using (
    public.get_my_role() = 'admin'
    or agen_id = public.get_my_pangkalan_id()
    or (public.get_my_role() = 'pelanggan' and status <> 'dijadwalkan')
  );

drop policy if exists pesanan_select on public.pesanan_otw;
create policy pesanan_select on public.pesanan_otw for select to authenticated
  using (
    pelanggan_id = auth.uid()
    or public.get_my_role() = 'admin'
    or public.is_my_distribusi(distribusi_id)
  );

drop policy if exists jadwal_select     on public.jadwal_pangkalan;
drop policy if exists jadwal_agen_write on public.jadwal_pangkalan;
drop policy if exists jadwal_admin_all  on public.jadwal_pangkalan;
create policy jadwal_select on public.jadwal_pangkalan for select to authenticated
  using (
    public.get_my_role() = 'admin'
    or agen_id = public.get_my_pangkalan_id()
    or exists (select 1 from public.agen_pangkalan p where p.id = agen_id and p.status_aktif)
  );
create policy jadwal_agen_write on public.jadwal_pangkalan for all to authenticated
  using (public.get_my_role() = 'agen' and agen_id = public.get_my_pangkalan_id())
  with check (public.get_my_role() = 'agen' and agen_id = public.get_my_pangkalan_id());
create policy jadwal_admin_all on public.jadwal_pangkalan for all to authenticated
  using (public.get_my_role() = 'admin') with check (public.get_my_role() = 'admin');

drop policy if exists laporan_select on public.laporan_penyimpangan;
create policy laporan_select on public.laporan_penyimpangan for select to authenticated
  using (public.get_my_role() = 'admin' or pelapor_id = auth.uid());

drop policy if exists audit_select on public.log_audit;
create policy audit_select on public.log_audit for select to authenticated
  using (public.get_my_role() = 'admin');

-- hak akses grant dan revoke

grant usage on schema public to anon, authenticated;

grant select, update                 on public.users                to authenticated;
grant select, insert, update, delete on public.agen_pangkalan       to authenticated;
grant select, insert, delete         on public.follow_agen          to authenticated;
grant select                         on public.batch_pengiriman     to authenticated;
grant select                         on public.distribusi_gas       to authenticated;
grant select                         on public.pesanan_otw          to authenticated;
grant select, insert, update, delete on public.jadwal_pangkalan     to authenticated;
grant select                         on public.laporan_penyimpangan to authenticated;
grant select                         on public.log_audit            to authenticated;

grant execute on function public.get_my_role()                                              to authenticated;
grant execute on function public.get_my_pangkalan_id()                                      to authenticated;
grant execute on function public.is_my_distribusi(uuid)                                     to authenticated;
grant execute on function public.assign_agen(uuid, uuid)                                    to authenticated;
grant execute on function public.set_foto_pangkalan(uuid, text)                             to authenticated;
grant execute on function public.set_identitas_warga(text, text, text)                      to authenticated;
grant execute on function public.kadaluarsakan_pesanan_otw()                                to authenticated;
grant execute on function public.buat_distribusi(integer, timestamptz, integer, uuid)       to authenticated;
grant execute on function public.bagikan_gas(uuid)                                          to authenticated;
grant execute on function public.tutup_distribusi(uuid)                                     to authenticated;
grant execute on function public.klaim_gas(uuid, text)                                      to authenticated;
grant execute on function public.batalkan_pesanan_otw(uuid)                                 to authenticated;
grant execute on function public.tandai_sudah_ambil(uuid)                                   to authenticated;
grant execute on function public.jual_offline_warga(uuid, text, text, text, text)           to authenticated;
grant execute on function public.buat_batch_pengiriman(integer, integer, text)              to authenticated;
grant execute on function public.tutup_batch_rekonsiliasi(uuid, integer, integer, integer, text, text) to authenticated;
grant execute on function public.verifikasi_batch_admin(uuid, text, text)                   to authenticated;
grant execute on function public.kirim_laporan_penyimpangan(uuid, text, text)               to authenticated;
grant execute on function public.proses_laporan_admin(uuid, text, text)                     to authenticated;
grant execute on function public.jumlah_follower()                                          to authenticated;
grant execute on function public.dashboard_admin()                                          to authenticated;

-- rpc buat, bagikan, dan tutup distribusi

create or replace function public.buat_distribusi(
  p_stok          integer,
  p_waktu         timestamptz default now(),
  p_kuota_offline integer default 0,
  p_batch_id      uuid default null
)
returns public.distribusi_gas
language plpgsql security definer
set search_path = public
as $$
declare
  v_p       public.agen_pangkalan;
  v_row     public.distribusi_gas;
  v_offline integer := greatest(coalesce(p_kuota_offline, 0), 0);
  v_online  integer;
  v_batch   uuid := p_batch_id;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'agen' then
    raise exception 'Hanya Agen Gas yang dapat membuka distribusi';
  end if;

  select * into v_p from public.agen_pangkalan where agen_user_id = auth.uid();
  if not found then raise exception 'Akun Anda belum dihubungkan ke pangkalan oleh Admin'; end if;
  if not v_p.status_aktif then raise exception 'Pangkalan Anda sedang dinonaktifkan'; end if;
  if p_stok is null or p_stok <= 0 then raise exception 'Stok awal harus > 0'; end if;
  if v_offline >= p_stok then raise exception 'Kuota offline harus lebih kecil dari stok awal'; end if;

  if exists (select 1 from public.distribusi_gas
             where agen_id = v_p.id and status in ('dijadwalkan','dibuka','habis')) then
    raise exception 'Masih ada sesi distribusi yang aktif. Tutup terlebih dahulu.';
  end if;

  if v_batch is null then
    select id into v_batch
      from public.batch_pengiriman
     where agen_id = v_p.id and status = 'aktif'
     order by created_at desc
     limit 1;
  end if;

  v_online := p_stok - v_offline;

  insert into public.distribusi_gas (
    agen_id, batch_id, waktu_bagikan, stok_awal, stok_sisa,
    kuota_online, kuota_offline, stok_offline_sisa, status
  )
  values (
    v_p.id, v_batch, coalesce(p_waktu, now()), p_stok, v_online,
    v_online, v_offline, v_offline, 'dijadwalkan'
  )
  returning * into v_row;

  insert into public.log_audit (actor_id, aksi, entitas, entitas_id, detail)
  values (auth.uid(), 'buat_distribusi', 'distribusi_gas', v_row.id,
          jsonb_build_object('stok_awal', p_stok, 'kuota_online', v_online, 'kuota_offline', v_offline));

  return v_row;
end;
$$;

create or replace function public.bagikan_gas(p_distribusi_id uuid)
returns public.distribusi_gas
language plpgsql security definer
set search_path = public
as $$
declare
  v public.distribusi_gas;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'agen' then
    raise exception 'Hanya Agen Gas yang dapat membagikan gas';
  end if;

  select d.* into v
  from public.distribusi_gas d
  join public.agen_pangkalan p on p.id = d.agen_id
  where d.id = p_distribusi_id and p.agen_user_id = auth.uid()
  for update of d;
  if not found then raise exception 'Distribusi tidak ditemukan atau bukan milik pangkalan Anda'; end if;
  if v.status <> 'dijadwalkan' then raise exception 'Distribusi ini sudah disiarkan atau sudah ditutup'; end if;

  update public.distribusi_gas
     set status = 'dibuka', waktu_bagikan = now()
   where id = p_distribusi_id
  returning * into v;
  return v;
end;
$$;

create or replace function public.tutup_distribusi(p_distribusi_id uuid)
returns public.distribusi_gas
language plpgsql security definer
set search_path = public
as $$
declare
  v public.distribusi_gas;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'agen' then
    raise exception 'Hanya Agen Gas yang dapat menutup distribusi';
  end if;

  select d.* into v
  from public.distribusi_gas d
  join public.agen_pangkalan p on p.id = d.agen_id
  where d.id = p_distribusi_id and p.agen_user_id = auth.uid()
  for update of d;
  if not found then raise exception 'Distribusi tidak ditemukan atau bukan milik pangkalan Anda'; end if;
  if v.status = 'selesai' then raise exception 'Distribusi sudah ditutup'; end if;

  update public.pesanan_otw
     set status = 'dibatalkan', updated_at = now()
   where distribusi_id = p_distribusi_id and status = 'sedang_otw';

  update public.distribusi_gas set status = 'selesai'
   where id = p_distribusi_id
  returning * into v;
  return v;
end;
$$;

-- rpc identitas nik dan kedaluwarsa tiket

create or replace function public.set_identitas_warga(
  p_no_hp     text,
  p_nik_hash  text,
  p_nik_last4 text
)
returns public.users
language plpgsql security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_row public.users;
begin
  if v_uid is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if p_no_hp is null or length(trim(p_no_hp)) < 10 then
    raise exception 'Nomor HP tidak valid';
  end if;
  if p_nik_hash is null or length(trim(p_nik_hash)) < 32 then
    raise exception 'Hash NIK tidak valid';
  end if;

  update public.users
     set no_hp     = trim(p_no_hp),
         nik_hash  = trim(p_nik_hash),
         nik_last4 = left(regexp_replace(coalesce(p_nik_last4,''), '\D', '', 'g'), 4)
   where id = v_uid
  returning * into v_row;

  return v_row;
end;
$$;

create or replace function public.kadaluarsakan_pesanan_otw()
returns integer
language plpgsql security definer
set search_path = public
as $$
declare
  v_rec   record;
  v_count integer := 0;
begin
  for v_rec in
    select id, distribusi_id, jumlah
      from public.pesanan_otw
     where status = 'sedang_otw'
       and jalur = 'online'
       and kedaluwarsa_at <= now()
     for update skip locked
  loop
    update public.pesanan_otw
       set status = 'kedaluwarsa', updated_at = now()
     where id = v_rec.id;

    update public.distribusi_gas
       set stok_sisa = least(stok_sisa + v_rec.jumlah, coalesce(kuota_online, stok_awal)),
           status    = case when status = 'habis' then 'dibuka' else status end
     where id = v_rec.distribusi_id
       and status in ('dibuka','habis');

    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- rpc klaim gas, batal, dan tandai ambil

create or replace function public.klaim_gas(
  p_distribusi_id uuid,
  p_device_id     text default null
)
returns public.pesanan_otw
language plpgsql security definer
set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  v_user  public.users;
  v_d     public.distribusi_gas;
  v_row   public.pesanan_otw;
  v_today date := (now() at time zone 'Asia/Jakarta')::date;
begin
  if v_uid is null then raise exception 'Sesi login tidak ditemukan'; end if;

  perform public.kadaluarsakan_pesanan_otw();

  select * into v_user from public.users where id = v_uid;
  if v_user.role is distinct from 'pelanggan' then
    raise exception 'Hanya Pelanggan yang dapat memesan jatah gas';
  end if;

  if exists (
    select 1 from public.pesanan_otw
     where tanggal_wib = v_today
       and status in ('sedang_otw','sudah_diambil')
       and pelanggan_id = v_uid
  ) then
    raise exception 'Batas harian tercapai: Anda sudah memesan 1 tabung gas hari ini.';
  end if;

  if v_user.nik_hash is not null and exists (
    select 1 from public.pesanan_otw
     where tanggal_wib = v_today
       and status in ('sedang_otw','sudah_diambil')
       and nik_hash = v_user.nik_hash
  ) then
    raise exception 'NIK ini sudah dipakai untuk membeli 1 tabung gas hari ini (baik online maupun offline).';
  end if;

  if p_device_id is not null and length(trim(p_device_id)) >= 8 and exists (
    select 1 from public.pesanan_otw
     where tanggal_wib = v_today
       and status in ('sedang_otw','sudah_diambil')
       and device_id = trim(p_device_id)
  ) then
    raise exception 'Perangkat ini sudah digunakan untuk memesan 1 tabung gas hari ini.';
  end if;

  select * into v_d from public.distribusi_gas where id = p_distribusi_id for update;
  if not found then raise exception 'Distribusi tidak ditemukan'; end if;
  if v_d.status = 'dijadwalkan' then raise exception 'Pembagian gas belum dibuka oleh agen'; end if;
  if v_d.status = 'selesai' then raise exception 'Sesi distribusi sudah ditutup'; end if;
  if v_d.status <> 'dibuka' or v_d.stok_sisa <= 0 then
    raise exception 'Maaf, kuota online sudah habis. Warga tanpa HP tetap dilayani via kuota offline.';
  end if;

  update public.distribusi_gas
     set stok_sisa    = stok_sisa - 1,
         kode_counter = kode_counter + 1,
         status       = case when stok_sisa - 1 = 0 then 'habis' else status end
   where id = p_distribusi_id
  returning * into v_d;

  insert into public.pesanan_otw (
    distribusi_id, pelanggan_id, nama_pelanggan, kode_booking,
    jumlah, status, jalur, nik_hash, nik_last4, device_id,
    tanggal_wib, kedaluwarsa_at
  )
  values (
    p_distribusi_id, v_uid, v_user.nama,
    '#GAS-' || lpad(v_d.kode_counter::text, 3, '0'),
    1, 'sedang_otw', 'online', v_user.nik_hash, v_user.nik_last4,
    nullif(trim(coalesce(p_device_id,'')), ''),
    v_today, now() + interval '30 minutes'
  )
  returning * into v_row;

  return v_row;
end;
$$;

create or replace function public.batalkan_pesanan_otw(p_pesanan_id uuid)
returns public.pesanan_otw
language plpgsql security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_did uuid;
  v_d   public.distribusi_gas;
  v_p   public.pesanan_otw;
begin
  if v_uid is null then raise exception 'Sesi login tidak ditemukan'; end if;

  select distribusi_id into v_did from public.pesanan_otw where id = p_pesanan_id;
  if not found then raise exception 'Pesanan tidak ditemukan'; end if;

  select * into v_d from public.distribusi_gas where id = v_did for update;
  select * into v_p from public.pesanan_otw   where id = p_pesanan_id for update;

  if v_p.pelanggan_id <> v_uid and not public.is_my_distribusi(v_did) then
    raise exception 'Anda tidak berhak membatalkan pesanan ini';
  end if;
  if v_p.status <> 'sedang_otw' then
    raise exception 'Pesanan sudah berstatus %', v_p.status;
  end if;

  update public.pesanan_otw
     set status = 'dibatalkan', updated_at = now()
   where id = p_pesanan_id
  returning * into v_p;

  if v_d.status in ('dibuka','habis') then
    update public.distribusi_gas
       set stok_sisa = least(stok_sisa + v_p.jumlah, coalesce(kuota_online, stok_awal)),
           status    = case when status = 'habis' then 'dibuka' else status end
     where id = v_did;
  end if;

  return v_p;
end;
$$;

create or replace function public.tandai_sudah_ambil(p_pesanan_id uuid)
returns public.pesanan_otw
language plpgsql security definer
set search_path = public
as $$
declare
  v_p public.pesanan_otw;
  v_d public.distribusi_gas;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'agen' then
    raise exception 'Hanya Agen Gas yang dapat mengonfirmasi pengambilan';
  end if;

  perform public.kadaluarsakan_pesanan_otw();

  select * into v_p from public.pesanan_otw where id = p_pesanan_id for update;
  if not found then raise exception 'Pesanan tidak ditemukan'; end if;
  if not public.is_my_distribusi(v_p.distribusi_id) then
    raise exception 'Pesanan ini bukan milik pangkalan Anda';
  end if;
  if v_p.status = 'kedaluwarsa' then
    raise exception 'Tiket sudah kedaluwarsa (lewat 30 menit). Pelanggan harus memesan ulang.';
  end if;
  if v_p.status <> 'sedang_otw' then
    raise exception 'Pesanan sudah berstatus %', v_p.status;
  end if;

  update public.pesanan_otw
     set status = 'sudah_diambil', updated_at = now()
   where id = p_pesanan_id
  returning * into v_p;

  select * into v_d from public.distribusi_gas where id = v_p.distribusi_id;
  if v_d.batch_id is not null then
    update public.batch_pengiriman
       set terjual_online = terjual_online + v_p.jumlah
     where id = v_d.batch_id;
  end if;

  return v_p;
end;
$$;

-- bucket foto dan assign agen

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('foto-pangkalan', 'foto-pangkalan', true, 5242880, array['image/jpeg','image/png','image/webp']),
  ('bukti-retur',    'bukti-retur',    true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists foto_pangkalan_select on storage.objects;
drop policy if exists foto_pangkalan_insert on storage.objects;
drop policy if exists foto_pangkalan_update on storage.objects;
drop policy if exists foto_pangkalan_delete on storage.objects;
create policy foto_pangkalan_select on storage.objects for select to authenticated
  using (bucket_id = 'foto-pangkalan');
create policy foto_pangkalan_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'foto-pangkalan'
    and (public.get_my_role() = 'admin'
         or (public.get_my_role() = 'agen' and (storage.foldername(name))[1] = public.get_my_pangkalan_id()::text))
  );
create policy foto_pangkalan_update on storage.objects for update to authenticated
  using (
    bucket_id = 'foto-pangkalan'
    and (public.get_my_role() = 'admin'
         or (public.get_my_role() = 'agen' and (storage.foldername(name))[1] = public.get_my_pangkalan_id()::text))
  );
create policy foto_pangkalan_delete on storage.objects for delete to authenticated
  using (
    bucket_id = 'foto-pangkalan'
    and (public.get_my_role() = 'admin'
         or (public.get_my_role() = 'agen' and (storage.foldername(name))[1] = public.get_my_pangkalan_id()::text))
  );

drop policy if exists bukti_retur_select on storage.objects;
drop policy if exists bukti_retur_insert on storage.objects;
create policy bukti_retur_select on storage.objects for select to authenticated
  using (
    bucket_id = 'bukti-retur'
    and (public.get_my_role() = 'admin'
         or (public.get_my_role() = 'agen' and (storage.foldername(name))[1] = public.get_my_pangkalan_id()::text))
  );
create policy bukti_retur_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'bukti-retur'
    and (public.get_my_role() = 'admin'
         or (public.get_my_role() = 'agen' and (storage.foldername(name))[1] = public.get_my_pangkalan_id()::text))
  );

create or replace function public.assign_agen(p_pangkalan_id uuid, p_user_id uuid default null)
returns public.agen_pangkalan
language plpgsql security definer
set search_path = public
as $$
declare
  v_p    public.agen_pangkalan;
  v_role text;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'admin' then
    raise exception 'Hanya Admin yang dapat menghubungkan agen';
  end if;

  select * into v_p from public.agen_pangkalan where id = p_pangkalan_id for update;
  if not found then raise exception 'Pangkalan tidak ditemukan'; end if;

  if v_p.agen_user_id is not null and v_p.agen_user_id is distinct from p_user_id then
    update public.users set role = 'pelanggan'
      where id = v_p.agen_user_id and role = 'agen';
    update public.agen_pangkalan set agen_user_id = null where id = p_pangkalan_id;
  end if;

  if p_user_id is not null then
    select role into v_role from public.users where id = p_user_id;
    if not found then raise exception 'Pengguna tidak ditemukan'; end if;
    if v_role = 'admin' then raise exception 'Akun Admin tidak dapat dijadikan Agen'; end if;

    update public.agen_pangkalan set agen_user_id = null
      where agen_user_id = p_user_id and id <> p_pangkalan_id;

    update public.users set role = 'agen' where id = p_user_id;
    update public.agen_pangkalan set agen_user_id = p_user_id where id = p_pangkalan_id;
  end if;

  select * into v_p from public.agen_pangkalan where id = p_pangkalan_id;
  return v_p;
end;
$$;

-- rpc offline, batch, laporan, dashboard admin

create or replace function public.jual_offline_warga(
  p_distribusi_id uuid,
  p_nama_warga    text,
  p_nik_hash      text,
  p_nik_last4     text,
  p_alasan        text default 'tidak_punya_hp'
)
returns public.pesanan_otw
language plpgsql security definer
set search_path = public
as $$
declare
  v_d     public.distribusi_gas;
  v_row   public.pesanan_otw;
  v_today date := (now() at time zone 'Asia/Jakarta')::date;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'agen' then
    raise exception 'Hanya Agen Gas yang dapat mencatat penjualan offline';
  end if;
  if not public.is_my_distribusi(p_distribusi_id) then
    raise exception 'Distribusi ini bukan milik pangkalan Anda';
  end if;

  if exists (
    select 1 from public.pesanan_otw
     where tanggal_wib = v_today
       and status in ('sedang_otw','sudah_diambil')
       and nik_hash = p_nik_hash
  ) then
    raise exception 'NIK ini sudah tercatat membeli 1 tabung gas hari ini (online/offline).';
  end if;

  select * into v_d from public.distribusi_gas where id = p_distribusi_id for update;
  if v_d.stok_offline_sisa <= 0 then
    raise exception 'Kuota khusus warga offline/gaptek sudah habis.';
  end if;

  update public.distribusi_gas
     set stok_offline_sisa = stok_offline_sisa - 1,
         offline_counter   = offline_counter + 1
   where id = p_distribusi_id
  returning * into v_d;

  insert into public.pesanan_otw (
    distribusi_id, pelanggan_id, nama_pelanggan, kode_booking,
    jumlah, status, jalur, alasan_offline, nik_hash, nik_last4,
    tanggal_wib, kedaluwarsa_at
  )
  values (
    p_distribusi_id, null, trim(p_nama_warga),
    '#OFF-' || lpad(v_d.offline_counter::text, 3, '0'),
    1, 'sudah_diambil', 'offline', p_alasan, p_nik_hash, p_nik_last4,
    v_today, now()
  )
  returning * into v_row;

  if v_d.batch_id is not null then
    update public.batch_pengiriman
       set terjual_offline = terjual_offline + 1
     where id = v_d.batch_id;
  end if;

  insert into public.log_audit (actor_id, aksi, entitas, entitas_id, detail)
  values (auth.uid(), 'jual_offline_warga', 'pesanan_otw', v_row.id,
          jsonb_build_object('kode', v_row.kode_booking, 'alasan', p_alasan, 'nik_last4', p_nik_last4));

  return v_row;
end;
$$;

create or replace function public.buat_batch_pengiriman(
  p_stok_awal integer,
  p_masa_hari integer default 3,
  p_catatan   text default null
)
returns public.batch_pengiriman
language plpgsql security definer
set search_path = public
as $$
declare
  v_p    public.agen_pangkalan;
  v_row  public.batch_pengiriman;
  v_kode text;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'agen' then
    raise exception 'Hanya Agen yang dapat mencatat batch masuk';
  end if;

  select * into v_p from public.agen_pangkalan where agen_user_id = auth.uid();
  if not found then raise exception 'Akun Anda belum dihubungkan ke pangkalan'; end if;

  v_kode := 'BCH-' || to_char(now() at time zone 'Asia/Jakarta', 'YYYYMMDD-HH24MI');

  insert into public.batch_pengiriman (
    agen_id, kode_batch, stok_awal, tanggal_datang, batas_akhir, catatan_retur
  )
  values (
    v_p.id, v_kode, p_stok_awal, now(),
    now() + make_interval(days => greatest(1, least(p_masa_hari, 14))),
    p_catatan
  )
  returning * into v_row;

  insert into public.log_audit (actor_id, aksi, entitas, entitas_id, detail)
  values (auth.uid(), 'buat_batch', 'batch_pengiriman', v_row.id,
          jsonb_build_object('kode_batch', v_kode, 'stok_awal', p_stok_awal, 'masa_hari', p_masa_hari));

  return v_row;
end;
$$;

create or replace function public.tutup_batch_rekonsiliasi(
  p_batch_id       uuid,
  p_retur_penyalur integer,
  p_tabung_kosong  integer,
  p_tabung_rusak   integer,
  p_catatan        text default null,
  p_foto_path      text default null
)
returns public.batch_pengiriman
language plpgsql security definer
set search_path = public
as $$
declare
  v_b       public.batch_pengiriman;
  v_selisih integer;
  v_status  text;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'agen' then
    raise exception 'Hanya Agen yang dapat menutup batch';
  end if;

  select * into v_b from public.batch_pengiriman where id = p_batch_id for update;
  if not found then raise exception 'Batch tidak ditemukan'; end if;
  if v_b.agen_id <> public.get_my_pangkalan_id() then
    raise exception 'Batch ini bukan milik pangkalan Anda';
  end if;

  v_selisih := v_b.stok_awal - (v_b.terjual_online + v_b.terjual_offline + greatest(0, p_retur_penyalur) + greatest(0, p_tabung_rusak));
  v_status  := case when v_selisih = 0 then 'selesai' else 'perlu_audit' end;

  update public.batch_pengiriman
     set retur_penyalur        = greatest(0, p_retur_penyalur),
         tabung_kosong_kembali = greatest(0, p_tabung_kosong),
         tabung_rusak          = greatest(0, p_tabung_rusak),
         selisih               = v_selisih,
         status                = v_status,
         catatan_retur         = p_catatan,
         foto_bukti_path       = p_foto_path,
         ditutup_at            = now()
   where id = p_batch_id
  returning * into v_b;

  insert into public.log_audit (actor_id, aksi, entitas, entitas_id, detail)
  values (auth.uid(), 'tutup_batch_rekonsiliasi', 'batch_pengiriman', v_b.id,
          jsonb_build_object('selisih', v_selisih, 'status', v_status, 'retur', p_retur_penyalur));

  return v_b;
end;
$$;

create or replace function public.verifikasi_batch_admin(
  p_batch_id uuid,
  p_status   text,
  p_catatan  text default null
)
returns public.batch_pengiriman
language plpgsql security definer
set search_path = public
as $$
declare v_b public.batch_pengiriman;
begin
  if public.get_my_role() is distinct from 'admin' then
    raise exception 'Hanya Admin yang dapat memverifikasi audit batch';
  end if;
  update public.batch_pengiriman
     set status = p_status,
         catatan_retur = coalesce(p_catatan, catatan_retur)
   where id = p_batch_id
  returning * into v_b;
  return v_b;
end;
$$;

create or replace function public.kirim_laporan_penyimpangan(
  p_agen_id   uuid,
  p_kategori  text,
  p_deskripsi text
)
returns public.laporan_penyimpangan
language plpgsql security definer
set search_path = public
as $$
declare v_row public.laporan_penyimpangan;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  insert into public.laporan_penyimpangan (agen_id, pelapor_id, kategori, deskripsi)
  values (p_agen_id, auth.uid(), p_kategori, trim(p_deskripsi))
  returning * into v_row;
  return v_row;
end;
$$;

create or replace function public.proses_laporan_admin(
  p_laporan_id uuid,
  p_status     text,
  p_catatan    text default null
)
returns public.laporan_penyimpangan
language plpgsql security definer
set search_path = public
as $$
declare v_row public.laporan_penyimpangan;
begin
  if public.get_my_role() is distinct from 'admin' then
    raise exception 'Hanya Admin yang dapat memproses laporan';
  end if;
  update public.laporan_penyimpangan
     set status = p_status,
         catatan_admin = coalesce(p_catatan, catatan_admin)
   where id = p_laporan_id
  returning * into v_row;
  return v_row;
end;
$$;

create or replace function public.jumlah_follower()
returns integer
language sql stable security definer
set search_path = public
as $$
  select count(*)::int from public.follow_agen
  where agen_id = public.get_my_pangkalan_id();
$$;

create or replace function public.dashboard_admin()
returns jsonb
language plpgsql security definer
set search_path = public
as $$
declare
  v_hari_ini date := (now() at time zone 'Asia/Jakarta')::date;
  v jsonb;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;
  if public.get_my_role() is distinct from 'admin' then
    raise exception 'Hanya Admin yang dapat melihat dashboard';
  end if;

  perform public.kadaluarsakan_pesanan_otw();

  select jsonb_build_object(
    'pangkalan_total',        (select count(*) from public.agen_pangkalan),
    'pangkalan_aktif',        (select count(*) from public.agen_pangkalan where status_aktif),
    'pangkalan_tanpa_agen',   (select count(*) from public.agen_pangkalan where agen_user_id is null),
    'pangkalan_tanpa_lokasi', (select count(*) from public.agen_pangkalan where latitude is null or longitude is null),
    'pangkalan_tanpa_foto',   (select count(*) from public.agen_pangkalan where foto_path is null),
    'agen_total',             (select count(*) from public.users where role = 'agen'),
    'pelanggan_total',        (select count(*) from public.users where role = 'pelanggan'),
    'follow_total',           (select count(*) from public.follow_agen),
    'sesi_total',             (select count(*) from public.distribusi_gas),
    'sesi_berjalan',          (select count(*) from public.distribusi_gas where status in ('dibuka','habis')),
    'sesi_dijadwalkan',       (select count(*) from public.distribusi_gas where status = 'dijadwalkan'),
    'stok_tersisa_live',      (select coalesce(sum(stok_sisa), 0) from public.distribusi_gas where status in ('dibuka','habis')),
    'stok_offline_live',      (select coalesce(sum(stok_offline_sisa), 0) from public.distribusi_gas where status in ('dibuka','habis')),
    'pesanan_total',          (select count(*) from public.pesanan_otw),
    'pesanan_otw',            (select count(*) from public.pesanan_otw where status = 'sedang_otw'),
    'pesanan_diambil',        (select count(*) from public.pesanan_otw where status = 'sudah_diambil'),
    'pesanan_batal',          (select count(*) from public.pesanan_otw where status = 'dibatalkan'),
    'pesanan_kedaluwarsa',    (select count(*) from public.pesanan_otw where status = 'kedaluwarsa'),
    'terjual_offline',        (select count(*) from public.pesanan_otw where jalur = 'offline'),
    'batch_aktif',            (select count(*) from public.batch_pengiriman where status = 'aktif'),
    'batch_perlu_audit',      (select count(*) from public.batch_pengiriman where status = 'perlu_audit'),
    'selisih_total',          (select coalesce(sum(abs(selisih)), 0) from public.batch_pengiriman where status = 'perlu_audit'),
    'laporan_baru',           (select count(*) from public.laporan_penyimpangan where status = 'baru'),
    'harian', (
      select coalesce(jsonb_agg(
               jsonb_build_object(
                 'tanggal',    to_char(g.d, 'YYYY-MM-DD'),
                 'diambil',    coalesce(s.diambil, 0),
                 'dibatalkan', coalesce(s.batal, 0))
               order by g.d), '[]'::jsonb)
      from generate_series(v_hari_ini - 6, v_hari_ini, interval '1 day') as g(d)
      left join (
        select (created_at at time zone 'Asia/Jakarta')::date as tgl,
               count(*) filter (where status = 'sudah_diambil') as diambil,
               count(*) filter (where status in ('dibatalkan','kedaluwarsa')) as batal
        from public.pesanan_otw
        where (created_at at time zone 'Asia/Jakarta')::date >= v_hari_ini - 6
        group by 1
      ) s on s.tgl = g.d::date
    ),
    'top_pangkalan', (
      select coalesce(jsonb_agg(to_jsonb(x)), '[]'::jsonb)
      from (
        select p.nama_pangkalan as nama,
               count(o.id) filter (where o.status = 'sudah_diambil') as diambil
        from public.agen_pangkalan p
        left join public.distribusi_gas d on d.agen_id = p.id
        left join public.pesanan_otw o    on o.distribusi_id = d.id
        group by p.id, p.nama_pangkalan
        order by diambil desc, p.nama_pangkalan
        limit 5
      ) x
    )
  ) into v;

  return v;
end;
$$;

-- rpc foto pangkalan

create or replace function public.set_foto_pangkalan(p_pangkalan_id uuid, p_path text)
returns public.agen_pangkalan
language plpgsql security definer
set search_path = public
as $$
declare
  v_role text := public.get_my_role();
  v_p    public.agen_pangkalan;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak ditemukan'; end if;

  if v_role = 'agen' then
    if p_pangkalan_id is distinct from public.get_my_pangkalan_id() then
      raise exception 'Anda hanya dapat mengubah foto pangkalan Anda sendiri';
    end if;
  elsif v_role is distinct from 'admin' then
    raise exception 'Anda tidak berhak mengubah foto pangkalan';
  end if;

  if p_path is not null and p_path not like (p_pangkalan_id::text || '/%') then
    raise exception 'Path foto tidak valid';
  end if;

  update public.agen_pangkalan set foto_path = p_path
   where id = p_pangkalan_id
  returning * into v_p;
  if not found then raise exception 'Pangkalan tidak ditemukan'; end if;
  return v_p;
end;
$$;

-- foto profil

alter table public.users add column if not exists foto_path text;

alter table public.users drop constraint if exists users_foto_path_milik_sendiri;
alter table public.users add constraint users_foto_path_milik_sendiri
  check (foto_path is null or foto_path like id::text || '/%');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('foto-profil', 'foto-profil', true, 5242880,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists foto_profil_select on storage.objects;
create policy foto_profil_select on storage.objects for select to authenticated
  using (bucket_id = 'foto-profil' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists foto_profil_insert on storage.objects;
create policy foto_profil_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'foto-profil' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists foto_profil_delete on storage.objects;
create policy foto_profil_delete on storage.objects for delete to authenticated
  using (bucket_id = 'foto-profil' and (storage.foldername(name))[1] = auth.uid()::text);

notify pgrst, 'reload schema';

-- realtime

alter table public.distribusi_gas replica identity full;
alter table public.pesanan_otw    replica identity full;

do $$
begin
  begin
    alter publication supabase_realtime add table public.distribusi_gas;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.pesanan_otw;
  exception when duplicate_object then null;
  end;
end $$;

-- notifikasi per pangkalan

alter table public.follow_agen
  add column if not exists notif_aktif boolean not null default true;

drop policy if exists follow_update on public.follow_agen;
create policy follow_update on public.follow_agen for update to authenticated
  using (pelanggan_id = auth.uid())
  with check (pelanggan_id = auth.uid());

revoke update on public.follow_agen from anon, authenticated;
grant update (notif_aktif) on public.follow_agen to authenticated;

grant select on public.follow_agen, public.agen_pangkalan to service_role;

notify pgrst, 'reload schema';

-- webhook onesignal pg_net

create or replace function public.notify_onesignal_webhook()
returns trigger
language plpgsql security definer
set search_path = public, net
as $$
begin
  perform net.http_post(
    url := 'https://hvqhkspvabugbupqtaqv.supabase.co/functions/v1/send-push-onesignal',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', 'sb_publishable__rxzvFF6aYOdMSeFmREuJw_OkE9554-',
      'Authorization', 'Bearer sb_publishable__rxzvFF6aYOdMSeFmREuJw_OkE9554-'
    ),
    body := jsonb_build_object(
      'type', tg_op,
      'table', tg_table_name,
      'schema', tg_table_schema,
      'record', to_jsonb(new),
      'old_record', case when tg_op = 'UPDATE' then to_jsonb(old) else null end
    )
  );
  return new;
end;
$$;

drop trigger if exists "push-distribusi-gas" on public.distribusi_gas;
create trigger "push-distribusi-gas"
  after insert or update on public.distribusi_gas
  for each row execute function public.notify_onesignal_webhook();

drop trigger if exists "push-pesanan-otw" on public.pesanan_otw;
create trigger "push-pesanan-otw"
  after update on public.pesanan_otw
  for each row execute function public.notify_onesignal_webhook();
