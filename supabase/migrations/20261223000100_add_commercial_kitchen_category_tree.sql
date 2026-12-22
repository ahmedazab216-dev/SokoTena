-- Add a proper commercial-kitchen branch beneath the existing restaurant equipment node.
-- Additive and idempotent: existing categories and product records are preserved.
begin;

with seed(slug, parent_slug, sort_order, en, sw, fr, ar) as (
  values
    ('commercial-kitchen-equipment','restaurant-equipment',1,'Commercial kitchen equipment','Vifaa vya jikoni vya biashara','Équipement de cuisine professionnelle','معدات المطابخ التجارية')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select s.slug,p.id,s.sort_order,jsonb_build_object('en',s.en,'sw',s.sw,'fr',s.fr,'ar',s.ar)
from seed s
join public.marketplace_categories p on p.slug=s.parent_slug
on conflict(slug) do update
set parent_id=excluded.parent_id,
    sort_order=excluded.sort_order,
    name_translations=excluded.name_translations;

with seed(slug, parent_slug, sort_order, en, sw, fr, ar) as (
  values
    ('popcorn-machines','commercial-kitchen-equipment',1,'Popcorn machines','Mashine za popcorn','Machines à popcorn','ماكينات فشار'),
    ('commercial-ovens','commercial-kitchen-equipment',2,'Commercial ovens','Oveni za biashara','Fours professionnels','أفران تجارية'),
    ('commercial-bakery-ovens','commercial-kitchen-equipment',3,'Commercial bakery ovens','Oveni za mikate za biashara','Fours de boulangerie professionnels','أفران مخابز تجارية'),
    ('industrial-mixers','commercial-kitchen-equipment',4,'Industrial mixers','Mashine za kuchanganya za viwandani','Mélangeurs industriels','خلاطات صناعية'),
    ('commercial-deep-fryers','commercial-kitchen-equipment',5,'Commercial deep fryers','Vikaangio vya mafuta vya biashara','Friteuses professionnelles','قلايات تجارية عميقة'),
    ('commercial-refrigeration','commercial-kitchen-equipment',6,'Commercial refrigerators & freezers','Friji na freezer za biashara','Réfrigérateurs et congélateurs professionnels','ثلاجات ومجمدات تجارية'),
    ('commercial-food-preparation','commercial-kitchen-equipment',7,'Commercial food preparation equipment','Vifaa vya kuandaa chakula vya biashara','Équipement professionnel de préparation alimentaire','معدات تحضير الطعام التجارية'),
    ('beverage-coffee-equipment','commercial-kitchen-equipment',8,'Beverage & coffee equipment','Vifaa vya vinywaji na kahawa','Équipement pour boissons et café','معدات المشروبات والقهوة'),
    ('food-display-warming','commercial-kitchen-equipment',9,'Food display & warming equipment','Vifaa vya kuonyesha na kupasha chakula','Équipement de présentation et maintien au chaud','معدات عرض وتسخين الطعام'),
    ('catering-supplies','commercial-kitchen-equipment',10,'Catering supplies','Vifaa vya upishi wa hafla','Fournitures de restauration','مستلزمات تقديم الطعام')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select s.slug,p.id,s.sort_order,jsonb_build_object('en',s.en,'sw',s.sw,'fr',s.fr,'ar',s.ar)
from seed s
join public.marketplace_categories p on p.slug=s.parent_slug
on conflict(slug) do update
set parent_id=excluded.parent_id,
    sort_order=excluded.sort_order,
    name_translations=excluded.name_translations;

commit;
