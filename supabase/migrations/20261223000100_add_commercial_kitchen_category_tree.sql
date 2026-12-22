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

-- Complete the Jiji-style commercial equipment branches in the live taxonomy.
-- Existing office, restaurant and generator nodes are relabelled consistently;
-- no product rows or category identifiers are recreated.
with seed(slug, parent_slug, sort_order, en, sw, fr, ar) as (
  values
    ('office-equipment','business-equipment',1,'Stationery & office equipment','Vifaa vya maandishi na ofisi','Papeterie et équipement de bureau','أدوات مكتبية ومعدات مكاتب'),
    ('restaurant-equipment','business-equipment',2,'Restaurant & catering equipment','Vifaa vya migahawa na upishi','Équipement de restaurant et de restauration','معدات المطاعم والتموين'),
    ('generators','business-equipment',3,'Generators & power equipment','Jenereta na vifaa vya umeme','Groupes électrogènes et alimentation','مولدات ومعدات الطاقة'),
    ('medical-equipment-supplies','business-equipment',4,'Medical equipment & supplies','Vifaa na mahitaji ya kitabibu','Équipement et fournitures médicales','معدات ومستلزمات طبية'),
    ('manufacturing-equipment','business-equipment',5,'Manufacturing equipment','Vifaa vya utengenezaji','Équipement de fabrication','معدات التصنيع'),
    ('retail-store-equipment','business-equipment',6,'Retail & store equipment','Vifaa vya maduka na rejareja','Équipement de vente au détail','معدات البيع بالتجزئة والمتاجر'),
    ('safety-equipment','business-equipment',7,'Safety equipment & protective gear','Vifaa vya usalama na kinga','Équipement de sécurité et protection','معدات السلامة والوقاية'),
    ('manufacturing-materials','business-equipment',8,'Manufacturing materials & supplies','Malighafi na vifaa vya uzalishaji','Matériaux et fournitures de fabrication','مواد ومستلزمات التصنيع'),
    ('salon-beauty-equipment','business-equipment',9,'Salon & beauty equipment','Vifaa vya saluni na urembo','Équipement de salon et beauté','معدات الصالونات والتجميل'),
    ('printing-graphics-equipment','business-equipment',10,'Printing & graphics equipment','Vifaa vya uchapishaji na michoro','Équipement d’impression et graphique','معدات الطباعة والرسوم'),
    ('stage-event-equipment','business-equipment',11,'Stage & event equipment','Vifaa vya jukwaa na hafla','Équipement de scène et événementiel','معدات المسارح والفعاليات')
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

with seed(slug, parent_slug, sort_order, en, sw, fr, ar) as (
  values
    ('display-showcases','retail-store-equipment',1,'Display showcases','Vitrini za kuonyesha bidhaa','Vitrines d’exposition','واجهات عرض المنتجات'),
    ('retail-displays','retail-store-equipment',2,'Retail displays','Vifaa vya kuonyesha bidhaa','Présentoirs de vente','حوامل عرض التجزئة'),
    ('commercial-scales','retail-store-equipment',3,'Commercial scales','Mizani ya biashara','Balances commerciales','موازين تجارية'),
    ('money-counting-machines','retail-store-equipment',4,'Money counting machines','Mashine za kuhesabu fedha','Compteuses de billets','آلات عد النقود'),
    ('store-shelving','retail-store-equipment',5,'Store shelving','Rafu za maduka','Rayonnages de magasin','أرفف المتاجر'),
    ('pos-equipment','retail-store-equipment',6,'POS equipment','Vifaa vya malipo na POS','Équipement de point de vente','معدات نقاط البيع'),
    ('industrial-machines','manufacturing-equipment',1,'Industrial machines','Mashine za viwandani','Machines industrielles','آلات صناعية'),
    ('water-treatment-machines','manufacturing-equipment',2,'Water treatment machines','Mashine za kutibu maji','Machines de traitement de l’eau','آلات معالجة المياه'),
    ('packaging-machines','manufacturing-equipment',3,'Packaging machines','Mashine za kufungasha bidhaa','Machines d’emballage','آلات التعبئة والتغليف'),
    ('workshop-equipment','manufacturing-equipment',4,'Workshop equipment','Vifaa vya karakana','Équipement d’atelier','معدات الورش'),
    ('diagnostic-medical-equipment','medical-equipment-supplies',1,'Diagnostic & medical equipment','Vifaa vya uchunguzi na tiba','Équipement de diagnostic et médical','معدات التشخيص والطب'),
    ('medical-consumables','medical-equipment-supplies',2,'Medical consumables & supplies','Vifaa tiba vinavyotumika','Consommables et fournitures médicales','مستهلكات ومستلزمات طبية'),
    ('protective-clothing','safety-equipment',1,'Protective clothing','Mavazi ya kinga','Vêtements de protection','ملابس واقية'),
    ('fire-safety-equipment','safety-equipment',2,'Fire safety equipment','Vifaa vya usalama wa moto','Équipement de sécurité incendie','معدات السلامة من الحريق'),
    ('industrial-safety-gear','safety-equipment',3,'Industrial safety gear','Vifaa vya kinga viwandani','Équipement de sécurité industrielle','معدات السلامة الصناعية'),
    ('salon-furniture','salon-beauty-equipment',1,'Salon furniture','Samani za saluni','Mobilier de salon','أثاث الصالونات'),
    ('hair-beauty-machines','salon-beauty-equipment',2,'Hair & beauty machines','Mashine za nywele na urembo','Machines de coiffure et beauté','آلات الشعر والتجميل'),
    ('printing-machines','printing-graphics-equipment',1,'Printing machines','Mashine za uchapishaji','Machines d’impression','آلات الطباعة'),
    ('graphic-design-equipment','printing-graphics-equipment',2,'Graphic & signage equipment','Vifaa vya michoro na mabango','Équipement graphique et signalétique','معدات الرسوم واللافتات'),
    ('stage-lighting-sound','stage-event-equipment',1,'Stage lighting & sound','Taa na sauti za jukwaa','Éclairage et sonorisation de scène','إضاءة وصوت المسرح'),
    ('event-furniture-tents','stage-event-equipment',2,'Event furniture & tents','Samani na mahema ya hafla','Mobilier et tentes événementiels','أثاث وخيام الفعاليات')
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
