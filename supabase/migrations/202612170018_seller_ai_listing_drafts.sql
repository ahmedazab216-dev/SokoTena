-- Private persistence for seller-side AI listing suggestions.
-- AI output is advisory only; sellers must review and explicitly publish a listing.
create table if not exists public.seller_ai_listing_drafts (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'draft'
    check (status in ('draft', 'reviewed', 'published', 'discarded')),
  input_language text not null default 'en'
    check (input_language in ('en', 'sw', 'fr', 'ar')),
  source_image_urls text[] not null default '{}'::text[]
    check (cardinality(source_image_urls) <= 8),
  product_category text not null default ''
    check (char_length(product_category) <= 100),
  suggested_title text not null default ''
    check (char_length(suggested_title) <= 160),
  suggested_description text not null default ''
    check (char_length(suggested_description) <= 3000),
  suggested_price_tzs bigint
    check (suggested_price_tzs is null or suggested_price_tzs > 0),
  suggested_condition text not null default ''
    check (char_length(suggested_condition) <= 80),
  missing_details jsonb not null default '[]'::jsonb
    check (jsonb_typeof(missing_details) = 'array'),
  seller_edits jsonb not null default '{}'::jsonb
    check (jsonb_typeof(seller_edits) = 'object'),
  published_product_id uuid references public.products(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '30 days'),
  constraint seller_ai_listing_drafts_published_product_owner_check
    check (status <> 'published' or published_product_id is not null)
);

create index if not exists seller_ai_listing_drafts_seller_created_idx
  on public.seller_ai_listing_drafts (seller_id, created_at desc);

create index if not exists seller_ai_listing_drafts_expiry_idx
  on public.seller_ai_listing_drafts (expires_at)
  where status in ('draft', 'reviewed');

alter table public.seller_ai_listing_drafts enable row level security;

drop policy if exists "Sellers read their own AI listing drafts"
  on public.seller_ai_listing_drafts;
create policy "Sellers read their own AI listing drafts"
  on public.seller_ai_listing_drafts
  for select to authenticated
  using ((select auth.uid()) = seller_id
    and exists (select 1 from public.profiles pr where pr.id = (select auth.uid()) and pr.role = 'seller'));

drop policy if exists "Sellers create their own AI listing drafts"
  on public.seller_ai_listing_drafts;
create policy "Sellers create their own AI listing drafts"
  on public.seller_ai_listing_drafts
  for insert to authenticated
  with check (
    (select auth.uid()) = seller_id
    and exists (select 1 from public.profiles pr where pr.id = (select auth.uid()) and pr.role = 'seller')
    and (
      published_product_id is null
      or exists (
        select 1 from public.products p
        where p.id = published_product_id
          and p.seller_id = (select auth.uid())
      )
    )
  );

drop policy if exists "Sellers update their own AI listing drafts"
  on public.seller_ai_listing_drafts;
create policy "Sellers update their own AI listing drafts"
  on public.seller_ai_listing_drafts
  for update to authenticated
  using ((select auth.uid()) = seller_id
    and exists (select 1 from public.profiles pr where pr.id = (select auth.uid()) and pr.role = 'seller'))
  with check (
    (select auth.uid()) = seller_id
    and exists (select 1 from public.profiles pr where pr.id = (select auth.uid()) and pr.role = 'seller')
    and (
      published_product_id is null
      or exists (
        select 1 from public.products p
        where p.id = published_product_id
          and p.seller_id = (select auth.uid())
      )
    )
  );

drop policy if exists "Sellers delete their own AI listing drafts"
  on public.seller_ai_listing_drafts;
create policy "Sellers delete their own AI listing drafts"
  on public.seller_ai_listing_drafts
  for delete to authenticated
  using ((select auth.uid()) = seller_id
    and exists (select 1 from public.profiles pr where pr.id = (select auth.uid()) and pr.role = 'seller'));

grant select, insert, update, delete
  on public.seller_ai_listing_drafts to authenticated;

comment on table public.seller_ai_listing_drafts is
  'Private seller-owned AI listing suggestions. Suggestions are not listings and never publish without seller action.';
comment on column public.seller_ai_listing_drafts.source_image_urls is
  'References to already-uploaded listing photos; image bytes are stored in Supabase Storage, not duplicated here.';
comment on column public.seller_ai_listing_drafts.suggested_price_tzs is
  'Non-binding suggested asking price in Tanzanian shillings, not a valuation or guaranteed sale price.';
