-- Expand Tanzania home and kitchen appliance taxonomy to match real Jiji search patterns.
-- Additive and idempotent: preserves existing categories and listings.
begin;

create table if not exists public.marketplace_brands (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.marketplace_categories(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 80),
  normalized_name text generated always as (lower(regexp_replace(trim(name), '\\s+', ' ', 'g'))) stored,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  unique (category_id, normalized_name)
);

alter table public.marketplace_brands enable row level security;
drop policy if exists "Public can read active marketplace brands" on public.marketplace_brands;
create policy "Public can read active marketplace brands"
  on public.marketplace_brands for select
  to anon, authenticated
  using (is_active = true);
revoke all on public.marketplace_brands from anon, authenticated;
grant select on public.marketplace_brands to anon, authenticated;

insert into public.marketplace_categories (slug, parent_id, sort_order, name_translations)
values
  ('kitchen-appliances', null, 65, jsonb_build_object(
    'en','Kitchen appliances','sw','Vifaa vya jikoni','fr','Appareils de cuisine','ar','أجهزة المطبخ'
  ))
on conflict (slug) do update
set name_translations=excluded.name_translations, is_active=true;

with seed(slug,parent_slug,sort_order,en,sw,fr,ar) as (
 values
 ('fans','home-appliances',1,'Fans','Feni','Ventilateurs','مراوح'),







 ('irons','home-appliances',8,'Irons','Pasi','Fers à repasser','مكاوي'),
 ('vacuum-cleaners','home-appliances',9,'Vacuum cleaners','Vifaa vya kufyonza vumbi','Aspirateurs','مكانس كهربائية'),
 ('air-coolers','home-appliances',10,'Air coolers','Vipoza hewa','Rafraîchisseurs d’air','مبردات هواء'),
 ('garment-steamers','home-appliances',11,'Garment steamers','Vifaa vya mvuke vya nguo','Défroisseurs vapeur','أجهزة بخار الملابس'),
 ('air-purifiers','home-appliances',12,'Air purifiers','Visafishaji hewa','Purificateurs d’air','منقيات الهواء'),
 ('water-heaters','home-appliances',13,'Water heaters','Hita za maji','Chauffe-eau','سخانات مياه'),
 ('humidifiers','home-appliances',14,'Humidifiers','Vifaa vya kuongeza unyevu','Humidificateurs','مرطبات هواء'),
 ('room-heaters','home-appliances',15,'Room heaters','Hita za vyumba','Radiateurs','مدافئ الغرف')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select s.slug,p.id,s.sort_order,jsonb_build_object('en',s.en,'sw',s.sw,'fr',s.fr,'ar',s.ar)
from seed s join public.marketplace_categories p on p.slug=s.parent_slug
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,
 name_translations=excluded.name_translations,is_active=true;

with seed(slug,parent_slug,sort_order,en,sw,fr,ar) as (
 values
 ('standing-fans','fans',1,'Standing fans','Feni za kusimama','Ventilateurs sur pied','مراوح قائمة'),
 ('ceiling-fans','fans',2,'Ceiling fans','Feni za dari','Ventilateurs de plafond','مراوح سقف'),
 ('portable-fans','fans',3,'Portable fans','Feni zinazobebeka','Ventilateurs portables','مراوح محمولة'),
 ('tower-fans','fans',4,'Tower fans','Feni za mnara','Ventilateurs colonne','مراوح برجية'),
 ('wall-fans','fans',5,'Wall fans','Feni za ukutani','Ventilateurs muraux','مراوح حائط'),
 ('table-fans','fans',6,'Table fans','Feni za mezani','Ventilateurs de table','مراوح طاولة'),
 ('rechargeable-fans','fans',7,'Rechargeable fans','Feni za kuchaji','Ventilateurs rechargeables','مراوح قابable')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select s.slug,p.id,s.sort_order,jsonb_build_object('en',s.en,'sw',s.sw,'fr',s.fr,'ar',s.ar)
from seed s join public.marketplace_categories p on p.slug=s.parent_slug
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,
 name_translations=excluded.name_translations,is_active=true;

with seed(slug,sort_order,en,sw,fr,ar) as (
 values
 ('refrigerators',1,'Refrigerators','Friji','Réfrigérateurs','ثلاجات'),
 ('cookers-ovens-kitchen',2,'Cookers & ovens','Majiko na oveni','Cuisinières et fours','مواقد وأفران'),
 ('chest-deep-freezers',3,'Chest and deep freezers','Freezer za kusimama na kulala','Congélateurs coffres','مجمدات'),
 ('ovens',4,'Ovens','Oveni','Fours','أفران'),
 ('blenders',5,'Blenders','Blenda','Mixeurs','خلاطات'),
 ('water-dispensers',6,'Water dispensers','Mashine za maji','Distributeurs d’eau','موزعات مياه'),
 ('microwaves',7,'Microwaves','Microwave','Micro-ondes','أفران ميكروويف'),
 ('kettles',8,'Kettles','Birika za umeme','Bouilloires','غلايات'),
 ('food-grinders',9,'Food grinders','Mashine za kusaga chakula','Broyeurs alimentaires','مطاحن طعام'),
 ('mixers',10,'Mixers','Mashine za kuchanganya','Mélangeurs','خلاطات'),
 ('air-fryers',11,'Air fryers','Vikaangio hewa','Friteuses à air','قلايات هوائية'),
 ('stoves',12,'Stoves','Majiko','Réchauds','مواقد'),
 ('juicers',13,'Juicers','Mashine za juisi','Extracteurs de jus','عصارات'),
 ('rice-cookers',14,'Rice cookers','Rice cooker','Cuiseurs à riz','أجهزة طبخ الأرز'),
 ('coffee-machines',15,'Coffee machines','Mashine za kahawa','Machines à café','ماكينات قهوة'),
 ('food-processors',16,'Food processors','Mashine za kusindika chakula','Robots culinaires','محضرات طعام'),
 ('deep-fryers',17,'Deep fryers','Vikaangio vya mafuta','Friteuses','قلايات عميقة'),
 ('dishwashers',18,'Dishwashers','Mashine za kuosha vyombo','Lave-vaisselle','غسالات أطباق'),
 ('toasters',19,'Toasters','Toaster','Grille-pain','محامص خبز'),
 ('ice-makers',20,'Ice makers','Mashine za barafu','Machines à glaçons','صانعات ثلج'),
 ('sandwich-makers',21,'Sandwich makers','Mashine za sandwich','Appareils à sandwich','صانعات شطائر'),
 ('meat-grinders',22,'Meat grinders','Mashine za kusaga nyama','Hachoirs à viande','مفارم لحوم'),
 ('popcorn-makers',23,'Popcorn makers','Mashine za popcorn','Machines à popcorn','ماكينات فشار'),
 ('breakfast-makers',24,'Breakfast maker machines','Mashine za kifungua kinywa','Appareils petit-déjeuner','أجهزة إفطار')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select s.slug,p.id,s.sort_order,jsonb_build_object('en',s.en,'sw',s.sw,'fr',s.fr,'ar',s.ar)
from seed s cross join public.marketplace_categories p
where p.slug='kitchen-appliances'
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,
 name_translations=excluded.name_translations,is_active=true;

insert into public.marketplace_brands(category_id,name,sort_order)
select c.id,v.name,v.sort_order
from (values
 ('home-appliances','Ailyons',1),('home-appliances','Arctic',2),('home-appliances','Ariston',3),
 ('home-appliances','Bajaj',4),('home-appliances','Beko',5),('home-appliances','Binatone',6),
 ('home-appliances','Black & Decker',7),('home-appliances','Bosch',8),('home-appliances','Bruhm',9),
 ('home-appliances','Dolphin',10),('home-appliances','Hisense',11),('home-appliances','LG',12),
 ('home-appliances','Midea',13),('home-appliances','Nasco',14),('home-appliances','Panasonic',15),
 ('home-appliances','Philips',16),('home-appliances','Ramtons',17),('home-appliances','Samsung',18),
 ('home-appliances','Sayona',19),('home-appliances','Sharp',20),('home-appliances','TCL',21),
 ('home-appliances','Von',22),('home-appliances','Westpoint',23),('home-appliances','Whirlpool',24),
 ('kitchen-appliances','Ailyons',1),('kitchen-appliances','Beko',2),('kitchen-appliances','Black & Decker',3),
 ('kitchen-appliances','Bosch',4),('kitchen-appliances','Braun',5),('kitchen-appliances','Bruhm',6),
 ('kitchen-appliances','Decakila',7),('kitchen-appliances','Hisense',8),('kitchen-appliances','Kenwood',9),
 ('kitchen-appliances','LG',10),('kitchen-appliances','Midea',11),('kitchen-appliances','Moulinex',12),
 ('kitchen-appliances','Nasco',13),('kitchen-appliances','Panasonic',14),('kitchen-appliances','Philips',15),
 ('kitchen-appliances','Raf',16),('kitchen-appliances','Ramtons',17),('kitchen-appliances','Samsung',18),
 ('kitchen-appliances','Sharp',19),('kitchen-appliances','Silver Crest',20),('kitchen-appliances','Sayona',21),
 ('kitchen-appliances','Sokany',22),('kitchen-appliances','TCL',23),('kitchen-appliances','Von',24),
 ('kitchen-appliances','Westpoint',25)
) as v(category_slug,name,sort_order)
join public.marketplace_categories c on c.slug=v.category_slug
on conflict(category_id,normalized_name) do update
set is_active=true,sort_order=excluded.sort_order;

commit;
