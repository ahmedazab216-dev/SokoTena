-- My Shop departments and whole-shelf gallery. Public shelf images are presentation media,
-- not individual searchable listings. Seller ownership is enforced by RLS and storage paths.
alter table public.seller_business_profiles
  add column if not exists banner_url text,
  add column if not exists gallery_urls text[] not null default '{}'::text[];

create table if not exists public.seller_shop_departments (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 80),
  description text not null default '' check (char_length(description) <= 500),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (seller_id, name)
);
create index if not exists seller_shop_departments_seller_sort_idx
  on public.seller_shop_departments(seller_id, sort_order, created_at);

create table if not exists public.seller_shop_shelves (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete cascade,
  department_id uuid references public.seller_shop_departments(id) on delete set null,
  title text not null check (char_length(trim(title)) between 1 and 100),
  caption text not null default '' check (char_length(caption) <= 1000),
  image_url text not null,
  price_notes jsonb not null default '[]'::jsonb
    check (jsonb_typeof(price_notes) = 'array'),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists seller_shop_shelves_public_idx
  on public.seller_shop_shelves(seller_id, is_active, sort_order, created_at desc);

alter table public.seller_shop_departments enable row level security;
alter table public.seller_shop_shelves enable row level security;

drop policy if exists "Public can view active shop departments" on public.seller_shop_departments;
create policy "Public can view active shop departments"
  on public.seller_shop_departments for select to anon, authenticated
  using (is_active and exists (
    select 1 from public.seller_business_profiles b
    where b.id = seller_id and b.is_public = true
  ));
drop policy if exists "Sellers manage own shop departments" on public.seller_shop_departments;
create policy "Sellers manage own shop departments"
  on public.seller_shop_departments for all to authenticated
  using (auth.uid() = seller_id and exists (
    select 1 from public.profiles p where p.id = auth.uid() and p.role = 'seller'
  ))
  with check (auth.uid() = seller_id and exists (
    select 1 from public.profiles p where p.id = auth.uid() and p.role = 'seller'
  ));

drop policy if exists "Public can view active shelves in public shops" on public.seller_shop_shelves;
create policy "Public can view active shelves in public shops"
  on public.seller_shop_shelves for select to anon, authenticated
  using (is_active and exists (
    select 1 from public.seller_business_profiles b
    where b.id = seller_id and b.is_public = true
  ));
drop policy if exists "Sellers manage own shop shelves" on public.seller_shop_shelves;
create policy "Sellers manage own shop shelves"
  on public.seller_shop_shelves for all to authenticated
  using (auth.uid() = seller_id and exists (
    select 1 from public.profiles p where p.id = auth.uid() and p.role = 'seller'
  ))
  with check (auth.uid() = seller_id and exists (
    select 1 from public.profiles p where p.id = auth.uid() and p.role = 'seller'
  ) and (
    department_id is null or exists (
      select 1 from public.seller_shop_departments d
      where d.id = department_id and d.seller_id = auth.uid()
    )
  ));

grant select on public.seller_shop_departments, public.seller_shop_shelves to anon, authenticated;
grant insert, update, delete on public.seller_shop_departments, public.seller_shop_shelves to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('sokotena-shop-media','sokotena-shop-media',true,12582912,
  array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=true,file_size_limit=excluded.file_size_limit,
  allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists "Sellers upload own shop media" on storage.objects;
create policy "Sellers upload own shop media" on storage.objects
for insert to authenticated with check (
  bucket_id='sokotena-shop-media'
  and (storage.foldername(name))[1]=(select auth.uid())::text
  and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='seller')
);
drop policy if exists "Sellers update own shop media" on storage.objects;
create policy "Sellers update own shop media" on storage.objects
for update to authenticated using (
  bucket_id='sokotena-shop-media' and (storage.foldername(name))[1]=(select auth.uid())::text
) with check (
  bucket_id='sokotena-shop-media' and (storage.foldername(name))[1]=(select auth.uid())::text
);
drop policy if exists "Sellers delete own shop media" on storage.objects;
create policy "Sellers delete own shop media" on storage.objects
for delete to authenticated using (
  bucket_id='sokotena-shop-media' and (storage.foldername(name))[1]=(select auth.uid())::text
);
drop policy if exists "Public can view shop media" on storage.objects;
create policy "Public can view shop media" on storage.objects
for select to anon, authenticated using (bucket_id='sokotena-shop-media');

comment on table public.seller_shop_shelves is
  'Public whole-shelf photo displays; these are gallery displays, not individual searchable products.';
comment on column public.seller_shop_shelves.price_notes is
  'Seller-entered price labels/notes only. Do not store unverified AI-inferred prices as facts.';
