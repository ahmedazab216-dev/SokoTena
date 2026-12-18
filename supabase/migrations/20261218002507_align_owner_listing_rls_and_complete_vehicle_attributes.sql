-- Align product ownership policies with the owner role already accepted by
-- the application and listing-media storage policy. Owners can still manage
-- only rows whose seller_id equals auth.uid().
begin;

drop policy if exists "Public and owners read products" on public.products;
create policy "Public and owners read products"
on public.products for select
to anon, authenticated
using (
  is_active = true
  or (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role = any (array['customer','seller','admin','owner']::text[])
    )
  )
);

drop policy if exists "Users insert own listings" on public.products;
create policy "Users insert own listings"
on public.products for insert
to authenticated
with check (
  seller_id = (select auth.uid())
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = any (array['customer','seller','admin','owner']::text[])
  )
);

drop policy if exists "Users update own listings" on public.products;
create policy "Users update own listings"
on public.products for update
to authenticated
using (
  seller_id = (select auth.uid())
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = any (array['customer','seller','admin','owner']::text[])
  )
)
with check (
  seller_id = (select auth.uid())
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = any (array['customer','seller','admin','owner']::text[])
  )
);

drop policy if exists "Users delete own listings" on public.products;
create policy "Users delete own listings"
on public.products for delete
to authenticated
using (
  seller_id = (select auth.uid())
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = any (array['customer','seller','admin','owner']::text[])
  )
);

-- Complete the database-backed attributes for vehicle parts, services and tyres.
insert into public.marketplace_category_attributes
  (category_id, attribute_key, label_translations, input_type, options, is_filterable, is_required, sort_order)
select c.id, v.attribute_key,
       jsonb_build_object('en',v.en,'sw',v.sw,'fr',v.fr,'ar',v.ar),
       v.input_type, v.options::jsonb, true, false, v.sort_order
from public.marketplace_categories c
join (values
 ('vehicle-parts','part_condition','Part condition','Hali ya kipuri','État de la pièce','حالة القطعة','select','["New","Used - tested","Used - untested","Refurbished"]',3),
 ('vehicle-parts','compatible_year_range','Compatible vehicle year(s)','Miaka ya gari inayofaa','Années de véhicule compatibles','سنوات المركبة المتوافقة','text','[]',4),
 ('vehicle-parts','part_number','Part number','Namba ya kipuri','Référence de la pièce','رقم القطعة','text','[]',5),
 ('vehicle-parts','warranty','Warranty available','Dhamana ipo','Garantie disponible','الضمان متاح','boolean','[]',6),
 ('vehicle-services','service_type','Vehicle service type','Aina ya huduma ya gari','Type de service automobile','نوع خدمة المركبة','select','["Mechanical repair","Body work & paint","Diagnostics","Tyre service","Towing & recovery","Car wash & detailing","Electrical repair","Other service"]',1),
 ('vehicle-services','service_area','Service area / district','Eneo la huduma / wilaya','Zone de service / district','منطقة الخدمة / الحي','text','[]',2),
 ('tyres-wheels','tyre_size','Tyre size','Ukubwa wa tairi','Taille du pneu','مقاس الإطار','text','[]',1),
 ('tyres-wheels','tyre_brand','Tyre brand','Chapa ya tairi','Marque du pneu','ماركة الإطار','text','[]',2),
 ('tyres-wheels','rim_diameter','Rim diameter (inches)','Kipenyo cha rim (inchi)','Diamètre de jante (pouces)','قطر الجنط (بوصة)','number','[]',3),
 ('tyres-wheels','tyre_condition','Tyre condition','Hali ya tairi','État du pneu','حالة الإطار','select','["New","Used - excellent","Used - good","Used - fair"]',4),
 ('tyres-wheels','quantity','Quantity available','Idadi inayopatikana','Quantité disponible','الكمية المتاحة','number','[]',5)
) as v(category_slug,attribute_key,en,sw,fr,ar,input_type,options,sort_order)
on c.slug=v.category_slug
on conflict(category_id,attribute_key) do update set
 label_translations=excluded.label_translations,
 input_type=excluded.input_type,
 options=excluded.options,
 is_filterable=excluded.is_filterable,
 is_required=excluded.is_required,
 sort_order=excluded.sort_order;

commit;
