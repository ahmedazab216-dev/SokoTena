-- Scalable Tanzania marketplace taxonomy and category-specific attributes.
-- Safe additive migration: does not rewrite, delete, or cap existing product listings.
begin;

create table if not exists public.marketplace_categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  parent_id uuid references public.marketplace_categories(id) on delete restrict,
  name_translations jsonb not null,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  constraint marketplace_categories_slug_format check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint marketplace_categories_translations_object check (jsonb_typeof(name_translations) = 'object')
);

create index if not exists marketplace_categories_parent_sort_idx
  on public.marketplace_categories(parent_id, sort_order) where is_active;

create table if not exists public.marketplace_category_attributes (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.marketplace_categories(id) on delete cascade,
  attribute_key text not null,
  label_translations jsonb not null,
  input_type text not null default 'text'
    check (input_type in ('text','number','select','multiselect','boolean','year','range')),
  options jsonb not null default '[]'::jsonb,
  is_filterable boolean not null default false,
  is_required boolean not null default false,
  sort_order integer not null default 0,
  unique(category_id, attribute_key),
  check (jsonb_typeof(label_translations) = 'object'),
  check (jsonb_typeof(options) in ('array','object'))
);

create index if not exists marketplace_category_attributes_category_idx
  on public.marketplace_category_attributes(category_id, sort_order);

-- Product browse and seller shop queries: indexes only, no listing-count ceiling.
create index if not exists products_seller_created_idx
  on public.products(seller_id, created_at desc, id desc);
create index if not exists products_category_path_gin_idx
  on public.products using gin(category_path);
create index if not exists products_attributes_gin_idx
  on public.products using gin(attributes);
create index if not exists products_active_category_created_idx
  on public.products(category, created_at desc, id desc)
  where is_active = true;

-- Public category tree; seller-owned product visibility remains governed by existing RLS.
alter table public.marketplace_categories enable row level security;
alter table public.marketplace_category_attributes enable row level security;

drop policy if exists "Anyone can read active marketplace categories" on public.marketplace_categories;
create policy "Anyone can read active marketplace categories"
  on public.marketplace_categories for select to anon, authenticated
  using (is_active = true);

drop policy if exists "Anyone can read marketplace category attributes" on public.marketplace_category_attributes;
create policy "Anyone can read marketplace category attributes"
  on public.marketplace_category_attributes for select to anon, authenticated
  using (exists (
    select 1 from public.marketplace_categories c
    where c.id = category_id and c.is_active = true
  ));

revoke all on public.marketplace_categories from anon, authenticated;
revoke all on public.marketplace_category_attributes from anon, authenticated;
grant select on public.marketplace_categories to anon, authenticated;
grant select on public.marketplace_category_attributes to anon, authenticated;

with category_seed(slug, parent_slug, sort_order, en, sw, fr, ar) as (
 values
 ('vehicles',null,10,'Vehicles','Magari na vyombo','Véhicules','المركبات'),
 ('cars','vehicles',1,'Cars','Magari','Voitures','سيارات'),
 ('suvs','vehicles',2,'SUVs','Magari SUV','SUV','سيارات دفع رباعي'),
 ('pickup-trucks','vehicles',3,'Pickup trucks','Pickup','Pick-up','بيك أب'),
 ('vans-buses-trucks','vehicles',4,'Vans, buses & trucks','Mabasi na malori','Vans, bus et camions','فانات وحافلات وشاحنات'),
 ('motorcycles','vehicles',5,'Motorcycles','Pikipiki','Motos','دراجات نارية'),
 ('three-wheelers','vehicles',6,'Three-wheelers','Bajaji','Trois-roues','تروسيكلات'),
 ('vehicle-parts','vehicles',7,'Vehicle parts & accessories','Vipuri na vifaa vya magari','Pièces et accessoires','قطع غيار وإكسسوارات'),
 ('tyres-wheels','vehicles',8,'Tyres & wheels','Matairi na magurudumu','Pneus et roues','إطارات وجنوط'),
 ('vehicle-services','vehicles',9,'Vehicle services','Huduma za magari','Services automobiles','خدمات المركبات'),
 ('property',null,20,'Property','Nyumba na ardhi','Immobilier','العقارات'),
 ('houses','property',1,'Houses','Nyumba','Maisons','منازل'),
 ('apartments','property',2,'Apartments','Apartimenti','Appartements','شقق'),
 ('rooms','property',3,'Rooms & studios','Vyumba','Chambres et studios','غرف واستوديوهات'),
 ('land','property',4,'Land & plots','Viwanja na ardhi','Terrains','أراضٍ وقطع'),
 ('commercial-property','property',5,'Commercial property','Majengo ya biashara','Locaux commerciaux','عقارات تجارية'),
 ('short-stay','property',6,'Short stays & holiday rentals','Malazi ya muda mfupi','Locations courte durée','إيجار قصير'),
 ('phones-tablets',null,30,'Phones & tablets','Simu na tableti','Téléphones et tablettes','هواتف وأجهزة لوحية'),
 ('smartphones','phones-tablets',1,'Smartphones','Simu janja','Smartphones','هواتف ذكية'),
 ('basic-phones','phones-tablets',2,'Basic phones','Simu za kawaida','Téléphones classiques','هواتف عادية'),
 ('tablets','phones-tablets',3,'Tablets','Tableti','Tablettes','أجهزة لوحية'),
 ('wearables','phones-tablets',4,'Smartwatches & wearables','Saa janja','Montres connectées','ساعات وأجهزة قابلة للارتداء'),
 ('phone-accessories','phones-tablets',5,'Phone accessories','Vifaa vya simu','Accessoires téléphone','إكسسوارات الهواتف'),
 ('computers',null,40,'Computers & networking','Kompyuta na mitandao','Informatique et réseaux','الكمبيوتر والشبكات'),
 ('laptops','computers',1,'Laptops','Laptop','Ordinateurs portables','لابتوب'),
 ('desktops','computers',2,'Desktop computers','Kompyuta za mezani','Ordinateurs de bureau','كمبيوتر مكتبي'),
 ('monitors-printers','computers',3,'Monitors & printers','Skrini na printa','Écrans et imprimantes','شاشات وطابعات'),
 ('computer-components','computers',4,'Computer parts','Vipuri vya kompyuta','Composants informatiques','قطع كمبيوتر'),
 ('networking','computers',5,'Networking equipment','Vifaa vya mtandao','Équipement réseau','معدات شبكات'),
 ('electronics',null,50,'Electronics','Elektroniki','Électronique','إلكترونيات'),
 ('televisions','electronics',1,'TVs','Runinga','Téléviseurs','تلفزيونات'),
 ('audio','electronics',2,'Audio & speakers','Sauti na spika','Audio et enceintes','صوت وسماعات'),
 ('cameras','electronics',3,'Cameras & photography','Kamera','Appareils photo','كاميرات وتصوير'),
 ('gaming','electronics',4,'Gaming & consoles','Michezo ya video','Jeux vidéo et consoles','ألعاب إلكترونية'),
 ('home-appliances',null,60,'Home appliances','Vifaa vya nyumbani','Électroménager','أجهزة منزلية'),
 ('refrigerators-freezers','home-appliances',1,'Fridges & freezers','Friji na freezer','Réfrigérateurs et congélateurs','ثلاجات وفريزر'),
 ('washing-machines','home-appliances',2,'Washing machines','Mashine za kufulia','Lave-linge','غسالات'),
 ('cookers-ovens','home-appliances',3,'Cookers & ovens','Majiko na oveni','Cuisinières et fours','بوتاجازات وأفران'),
 ('air-conditioners','home-appliances',4,'Air conditioners','Viyoyozi','Climatiseurs','مكيفات'),
 ('small-appliances','home-appliances',5,'Small appliances','Vifaa vidogo','Petit électroménager','أجهزة صغيرة'),
 ('furniture',null,70,'Furniture','Samani','Meubles','أثاث'),
 ('sofas','furniture',1,'Sofas & armchairs','Sofa','Canapés et fauteuils','أرائك وكراسي'),
 ('beds-mattresses','furniture',2,'Beds & mattresses','Vitanda na magodoro','Lits et matelas','أسرة ومراتب'),
 ('wardrobes-storage','furniture',3,'Wardrobes & storage','Makabati','Armoires et rangement','دواليب وتخزين'),
 ('tables-chairs','furniture',4,'Tables & chairs','Meza na viti','Tables et chaises','طاولات وكراسي'),
 ('office-furniture','furniture',5,'Office furniture','Samani za ofisi','Mobilier de bureau','أثاث مكتبي'),
 ('home-garden',null,80,'Home, kitchen & garden','Nyumbani, jikoni na bustani','Maison, cuisine et jardin','المنزل والمطبخ والحديقة'),
 ('kitchenware','home-garden',1,'Kitchenware','Vifaa vya jikoni','Ustensiles de cuisine','أدوات مطبخ'),
 ('home-decor','home-garden',2,'Home décor & lighting','Mapambo na taa','Décoration et éclairage','ديكور وإضاءة'),
 ('garden-outdoor','home-garden',3,'Garden & outdoor','Bustani na nje','Jardin et extérieur','حدائق وخارج المنزل'),
 ('clothing',null,90,'Fashion & clothing','Mavazi','Mode et vêtements','الأزياء والملابس'),
 ('mens-clothing','clothing',1,'Men clothing','Mavazi ya wanaume','Vêtements homme','ملابس رجالي'),
 ('womens-clothing','clothing',2,'Women clothing','Mavazi ya wanawake','Vêtements femme','ملابس حريمي'),
 ('kids-clothing','clothing',3,'Children clothing','Mavazi ya watoto','Vêtements enfants','ملابس أطفال'),
 ('traditional-wear','clothing',4,'Traditional & cultural wear','Mavazi ya asili','Tenues traditionnelles','ملابس تقليدية'),
 ('shoes-bags',null,100,'Shoes, bags & accessories','Viatu na mabegi','Chaussures et sacs','أحذية وحقائب'),
 ('mens-shoes','shoes-bags',1,'Men shoes','Viatu vya wanaume','Chaussures homme','أحذية رجالي'),
 ('womens-shoes','shoes-bags',2,'Women shoes','Viatu vya wanawake','Chaussures femme','أحذية حريمي'),
 ('kids-shoes','shoes-bags',3,'Children shoes','Viatu vya watoto','Chaussures enfants','أحذية أطفال'),
 ('bags-accessories','shoes-bags',4,'Bags & accessories','Mabegi na vifaa','Sacs et accessoires','حقائب وإكسسوارات'),
 ('beauty',null,110,'Health & beauty','Afya na urembo','Santé et beauté','الصحة والجمال'),
 ('skincare','beauty',1,'Skincare','Utunzaji wa ngozi','Soins de la peau','العناية بالبشرة'),
 ('haircare','beauty',2,'Hair care','Utunzaji wa nywele','Soins capillaires','العناية بالشعر'),
 ('makeup','beauty',3,'Makeup','Vipodozi','Maquillage','مكياج'),
 ('perfumes','beauty',4,'Perfumes','Manukato','Parfums','عطور'),
 ('baby-kids',null,120,'Baby & children','Watoto','Bébés et enfants','الأطفال والرضع'),
 ('baby-gear','baby-kids',1,'Baby gear & strollers','Vifaa vya watoto','Équipement bébé','مستلزمات الرضع'),
 ('toys','baby-kids',2,'Toys & games','Vichezeo','Jouets et jeux','ألعاب'),
 ('school-supplies','baby-kids',3,'School supplies','Vifaa vya shule','Fournitures scolaires','مستلزمات مدرسية'),
 ('sports',null,130,'Sports & outdoors','Michezo na nje','Sport et plein air','رياضة وأنشطة خارجية'),
 ('fitness','sports',1,'Fitness equipment','Vifaa vya mazoezi','Équipement fitness','معدات لياقة'),
 ('football','sports',2,'Football equipment','Vifaa vya mpira','Équipement de football','معدات كرة القدم'),
 ('bicycles','sports',3,'Bicycles & cycling','Baiskeli','Vélos et cyclisme','دراجات هوائية'),
 ('tools-building',null,140,'Tools & building materials','Zana na vifaa vya ujenzi','Outils et matériaux','أدوات ومواد بناء'),
 ('power-tools','tools-building',1,'Power tools','Zana za umeme','Outils électriques','أدوات كهربائية'),
 ('hand-tools','tools-building',2,'Hand tools','Zana za mkono','Outils à main','أدوات يدوية'),
 ('building-materials','tools-building',3,'Building materials','Vifaa vya ujenzi','Matériaux de construction','مواد بناء'),
 ('business-equipment',null,150,'Business & industrial equipment','Vifaa vya biashara na viwanda','Équipement professionnel','معدات تجارية وصناعية'),
 ('office-equipment','business-equipment',1,'Office equipment','Vifaa vya ofisi','Équipement de bureau','معدات مكتبية'),
 ('restaurant-equipment','business-equipment',2,'Restaurant & hotel equipment','Vifaa vya hoteli na migahawa','Équipement hôtelier','معدات مطاعم وفنادق'),
 ('generators','business-equipment',3,'Generators & power','Jenereta na umeme','Groupes électrogènes','مولدات وطاقة'),
 ('agriculture',null,160,'Agriculture & farming','Kilimo na ufugaji','Agriculture et élevage','الزراعة وتربية المواشي'),
 ('farm-machinery','agriculture',1,'Farm machinery','Mashine za kilimo','Machines agricoles','آلات زراعية'),
 ('livestock','agriculture',2,'Livestock & poultry','Mifugo na kuku','Bétail et volaille','مواشي ودواجن'),
 ('irrigation','agriculture',3,'Irrigation & supplies','Umwagiliaji','Irrigation et fournitures','ري ومستلزماته'),
 ('pets',null,170,'Pets & pet supplies','Wanyama vipenzi','Animaux et accessoires','حيوانات أليفة ومستلزماتها'),
 ('pet-food','pets',1,'Pet food','Chakula cha wanyama','Nourriture animale','طعام الحيوانات'),
 ('pet-accessories','pets',2,'Pet accessories','Vifaa vya wanyama','Accessoires animaux','إكسسوارات الحيوانات'),
 ('books-stationery',null,180,'Books & stationery','Vitabu na vifaa vya kuandikia','Livres et papeterie','كتب وقرطاسية'),
 ('services',null,190,'Services','Huduma','Services','خدمات'),
 ('repair-services','services',1,'Repair & maintenance','Matengenezo','Réparation et entretien','إصلاح وصيانة'),
 ('moving-delivery','services',2,'Moving & delivery','Usafirishaji','Déménagement et livraison','نقل وتوصيل'),
 ('cleaning-services','services',3,'Cleaning services','Usafi','Nettoyage','خدمات تنظيف'),
 ('events-services','services',4,'Events & photography','Matukio na upigaji picha','Événementiel et photographie','فعاليات وتصوير'),
 ('other',null,200,'Other','Nyingine','Autres','أخرى')
with category_seed(slug, parent_slug, sort_order, en, sw, fr, ar) as (
 values
 ('vehicles',null,10,'Vehicles','Magari na vyombo','Véhicules','المركبات'),
 ('cars','vehicles',1,'Cars','Magari','Voitures','سيارات'),
 ('suvs','vehicles',2,'SUVs','Magari SUV','SUV','سيارات دفع رباعي'),
 ('pickup-trucks','vehicles',3,'Pickup trucks','Pickup','Pick-up','بيك أب'),
 ('vans-buses-trucks','vehicles',4,'Vans, buses & trucks','Mabasi na malori','Vans, bus et camions','فانات وحافلات وشاحنات'),
 ('motorcycles','vehicles',5,'Motorcycles','Pikipiki','Motos','دراجات نارية'),
 ('three-wheelers','vehicles',6,'Three-wheelers','Bajaji','Trois-roues','تروسيكلات'),
 ('vehicle-parts','vehicles',7,'Vehicle parts & accessories','Vipuri na vifaa vya magari','Pièces et accessoires','قطع غيار وإكسسوارات'),
 ('tyres-wheels','vehicles',8,'Tyres & wheels','Matairi na magurudumu','Pneus et roues','إطارات وجنوط'),
 ('vehicle-services','vehicles',9,'Vehicle services','Huduma za magari','Services automobiles','خدمات المركبات'),
 ('property',null,20,'Property','Nyumba na ardhi','Immobilier','العقارات'),
 ('houses','property',1,'Houses','Nyumba','Maisons','منازل'),
 ('apartments','property',2,'Apartments','Apartimenti','Appartements','شقق'),
 ('rooms','property',3,'Rooms & studios','Vyumba','Chambres et studios','غرف واستوديوهات'),
 ('land','property',4,'Land & plots','Viwanja na ardhi','Terrains','أراضٍ وقطع'),
 ('commercial-property','property',5,'Commercial property','Majengo ya biashara','Locaux commerciaux','عقارات تجارية'),
 ('short-stay','property',6,'Short stays & holiday rentals','Malazi ya muda mfupi','Locations courte durée','إيجار قصير'),
 ('phones-tablets',null,30,'Phones & tablets','Simu na tableti','Téléphones et tablettes','هواتف وأجهزة لوحية'),
 ('smartphones','phones-tablets',1,'Smartphones','Simu janja','Smartphones','هواتف ذكية'),
 ('basic-phones','phones-tablets',2,'Basic phones','Simu za kawaida','Téléphones classiques','هواتف عادية'),
 ('tablets','phones-tablets',3,'Tablets','Tableti','Tablettes','أجهزة لوحية'),
 ('wearables','phones-tablets',4,'Smartwatches & wearables','Saa janja','Montres connectées','ساعات وأجهزة قابلة للارتداء'),
 ('phone-accessories','phones-tablets',5,'Phone accessories','Vifaa vya simu','Accessoires téléphone','إكسسوارات الهواتف'),
 ('computers',null,40,'Computers & networking','Kompyuta na mitandao','Informatique et réseaux','الكمبيوتر والشبكات'),
 ('laptops','computers',1,'Laptops','Laptop','Ordinateurs portables','لابتوب'),
 ('desktops','computers',2,'Desktop computers','Kompyuta za mezani','Ordinateurs de bureau','كمبيوتر مكتبي'),
 ('monitors-printers','computers',3,'Monitors & printers','Skrini na printa','Écrans et imprimantes','شاشات وطابعات'),
 ('computer-components','computers',4,'Computer parts','Vipuri vya kompyuta','Composants informatiques','قطع كمبيوتر'),
 ('networking','computers',5,'Networking equipment','Vifaa vya mtandao','Équipement réseau','معدات شبكات'),
 ('electronics',null,50,'Electronics','Elektroniki','Électronique','إلكترونيات'),
 ('televisions','electronics',1,'TVs','Runinga','Téléviseurs','تلفزيونات'),
 ('audio','electronics',2,'Audio & speakers','Sauti na spika','Audio et enceintes','صوت وسماعات'),
 ('cameras','electronics',3,'Cameras & photography','Kamera','Appareils photo','كاميرات وتصوير'),
 ('gaming','electronics',4,'Gaming & consoles','Michezo ya video','Jeux vidéo et consoles','ألعاب إلكترونية'),
 ('home-appliances',null,60,'Home appliances','Vifaa vya nyumbani','Électroménager','أجهزة منزلية'),
 ('refrigerators-freezers','home-appliances',1,'Fridges & freezers','Friji na freezer','Réfrigérateurs et congélateurs','ثلاجات وفريزر'),
 ('washing-machines','home-appliances',2,'Washing machines','Mashine za kufulia','Lave-linge','غسالات'),
 ('cookers-ovens','home-appliances',3,'Cookers & ovens','Majiko na oveni','Cuisinières et fours','بوتاجازات وأفران'),
 ('air-conditioners','home-appliances',4,'Air conditioners','Viyoyozi','Climatiseurs','مكيفات'),
 ('small-appliances','home-appliances',5,'Small appliances','Vifaa vidogo','Petit électroménager','أجهزة صغيرة'),
 ('furniture',null,70,'Furniture','Samani','Meubles','أثاث'),
 ('sofas','furniture',1,'Sofas & armchairs','Sofa','Canapés et fauteuils','أرائك وكراسي'),
 ('beds-mattresses','furniture',2,'Beds & mattresses','Vitanda na magodoro','Lits et matelas','أسرة ومراتب'),
 ('wardrobes-storage','furniture',3,'Wardrobes & storage','Makabati','Armoires et rangement','دواليب وتخزين'),
 ('tables-chairs','furniture',4,'Tables & chairs','Meza na viti','Tables et chaises','طاولات وكراسي'),
 ('office-furniture','furniture',5,'Office furniture','Samani za ofisi','Mobilier de bureau','أثاث مكتبي'),
 ('home-garden',null,80,'Home, kitchen & garden','Nyumbani, jikoni na bustani','Maison, cuisine et jardin','المنزل والمطبخ والحديقة'),
 ('kitchenware','home-garden',1,'Kitchenware','Vifaa vya jikoni','Ustensiles de cuisine','أدوات مطبخ'),
 ('home-decor','home-garden',2,'Home décor & lighting','Mapambo na taa','Décoration et éclairage','ديكور وإضاءة'),
 ('garden-outdoor','home-garden',3,'Garden & outdoor','Bustani na nje','Jardin et extérieur','حدائق وخارج المنزل'),
 ('clothing',null,90,'Fashion & clothing','Mavazi','Mode et vêtements','الأزياء والملابس'),
 ('mens-clothing','clothing',1,'Men clothing','Mavazi ya wanaume','Vêtements homme','ملابس رجالي'),
 ('womens-clothing','clothing',2,'Women clothing','Mavazi ya wanawake','Vêtements femme','ملابس حريمي'),
 ('kids-clothing','clothing',3,'Children clothing','Mavazi ya watoto','Vêtements enfants','ملابس أطفال'),
 ('traditional-wear','clothing',4,'Traditional & cultural wear','Mavazi ya asili','Tenues traditionnelles','ملابس تقليدية'),
 ('shoes-bags',null,100,'Shoes, bags & accessories','Viatu na mabegi','Chaussures et sacs','أحذية وحقائب'),
 ('mens-shoes','shoes-bags',1,'Men shoes','Viatu vya wanaume','Chaussures homme','أحذية رجالي'),
 ('womens-shoes','shoes-bags',2,'Women shoes','Viatu vya wanawake','Chaussures femme','أحذية حريمي'),
 ('kids-shoes','shoes-bags',3,'Children shoes','Viatu vya watoto','Chaussures enfants','أحذية أطفال'),
 ('bags-accessories','shoes-bags',4,'Bags & accessories','Mabegi na vifaa','Sacs et accessoires','حقائب وإكسسوارات'),
 ('beauty',null,110,'Health & beauty','Afya na urembo','Santé et beauté','الصحة والجمال'),
 ('skincare','beauty',1,'Skincare','Utunzaji wa ngozi','Soins de la peau','العناية بالبشرة'),
 ('haircare','beauty',2,'Hair care','Utunzaji wa nywele','Soins capillaires','العناية بالشعر'),
 ('makeup','beauty',3,'Makeup','Vipodozi','Maquillage','مكياج'),
 ('perfumes','beauty',4,'Perfumes','Manukato','Parfums','عطور'),
 ('baby-kids',null,120,'Baby & children','Watoto','Bébés et enfants','الأطفال والرضع'),
 ('baby-gear','baby-kids',1,'Baby gear & strollers','Vifaa vya watoto','Équipement bébé','مستلزمات الرضع'),
 ('toys','baby-kids',2,'Toys & games','Vichezeo','Jouets et jeux','ألعاب'),
 ('school-supplies','baby-kids',3,'School supplies','Vifaa vya shule','Fournitures scolaires','مستلزمات مدرسية'),
 ('sports',null,130,'Sports & outdoors','Michezo na nje','Sport et plein air','رياضة وأنشطة خارجية'),
 ('fitness','sports',1,'Fitness equipment','Vifaa vya mazoezi','Équipement fitness','معدات لياقة'),
 ('football','sports',2,'Football equipment','Vifaa vya mpira','Équipement de football','معدات كرة القدم'),
 ('bicycles','sports',3,'Bicycles & cycling','Baiskeli','Vélos et cyclisme','دراجات هوائية'),
 ('tools-building',null,140,'Tools & building materials','Zana na vifaa vya ujenzi','Outils et matériaux','أدوات ومواد بناء'),
 ('power-tools','tools-building',1,'Power tools','Zana za umeme','Outils électriques','أدوات كهربائية'),
 ('hand-tools','tools-building',2,'Hand tools','Zana za mkono','Outils à main','أدوات يدوية'),
 ('building-materials','tools-building',3,'Building materials','Vifaa vya ujenzi','Matériaux de construction','مواد بناء'),
 ('business-equipment',null,150,'Business & industrial equipment','Vifaa vya biashara na viwanda','Équipement professionnel','معدات تجارية وصناعية'),
 ('office-equipment','business-equipment',1,'Office equipment','Vifaa vya ofisi','Équipement de bureau','معدات مكتبية'),
 ('restaurant-equipment','business-equipment',2,'Restaurant & hotel equipment','Vifaa vya hoteli na migahawa','Équipement hôtelier','معدات مطاعم وفنادق'),
 ('generators','business-equipment',3,'Generators & power','Jenereta na umeme','Groupes électrogènes','مولدات وطاقة'),
 ('agriculture',null,160,'Agriculture & farming','Kilimo na ufugaji','Agriculture et élevage','الزراعة وتربية المواشي'),
 ('farm-machinery','agriculture',1,'Farm machinery','Mashine za kilimo','Machines agricoles','آلات زراعية'),
 ('livestock','agriculture',2,'Livestock & poultry','Mifugo na kuku','Bétail et volaille','مواشي ودواجن'),
 ('irrigation','agriculture',3,'Irrigation & supplies','Umwagiliaji','Irrigation et fournitures','ري ومستلزماته'),
 ('pets',null,170,'Pets & pet supplies','Wanyama vipenzi','Animaux et accessoires','حيوانات أليفة ومستلزماتها'),
 ('pet-food','pets',1,'Pet food','Chakula cha wanyama','Nourriture animale','طعام الحيوانات'),
 ('pet-accessories','pets',2,'Pet accessories','Vifaa vya wanyama','Accessoires animaux','إكسسوارات الحيوانات'),
 ('books-stationery',null,180,'Books & stationery','Vitabu na vifaa vya kuandikia','Livres et papeterie','كتب وقرطاسية'),
 ('services',null,190,'Services','Huduma','Services','خدمات'),
 ('repair-services','services',1,'Repair & maintenance','Matengenezo','Réparation et entretien','إصلاح وصيانة'),
 ('moving-delivery','services',2,'Moving & delivery','Usafirishaji','Déménagement et livraison','نقل وتوصيل'),
 ('cleaning-services','services',3,'Cleaning services','Usafi','Nettoyage','خدمات تنظيف'),
 ('events-services','services',4,'Events & photography','Matukio na upigaji picha','Événementiel et photographie','فعاليات وتصوير'),
 ('other',null,200,'Other','Nyingine','Autres','أخرى')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select slug,null,sort_order,jsonb_build_object('en',en,'sw',sw,'fr',fr,'ar',ar)
from category_seed where parent_slug is null
on conflict(slug) do update set sort_order=excluded.sort_order,name_translations=excluded.name_translations;

-- A separate statement gets a fresh snapshot and sees all root categories.
with category_seed(slug, parent_slug, sort_order, en, sw, fr, ar) as (
 values
 ('vehicles',null,10,'Vehicles','Magari na vyombo','Véhicules','المركبات'),
 ('cars','vehicles',1,'Cars','Magari','Voitures','سيارات'),
 ('suvs','vehicles',2,'SUVs','Magari SUV','SUV','سيارات دفع رباعي'),
 ('pickup-trucks','vehicles',3,'Pickup trucks','Pickup','Pick-up','بيك أب'),
 ('vans-buses-trucks','vehicles',4,'Vans, buses & trucks','Mabasi na malori','Vans, bus et camions','فانات وحافلات وشاحنات'),
 ('motorcycles','vehicles',5,'Motorcycles','Pikipiki','Motos','دراجات نارية'),
 ('three-wheelers','vehicles',6,'Three-wheelers','Bajaji','Trois-roues','تروسيكلات'),
 ('vehicle-parts','vehicles',7,'Vehicle parts & accessories','Vipuri na vifaa vya magari','Pièces et accessoires','قطع غيار وإكسسوارات'),
 ('tyres-wheels','vehicles',8,'Tyres & wheels','Matairi na magurudumu','Pneus et roues','إطارات وجنوط'),
 ('vehicle-services','vehicles',9,'Vehicle services','Huduma za magari','Services automobiles','خدمات المركبات'),
 ('property',null,20,'Property','Nyumba na ardhi','Immobilier','العقارات'),
 ('houses','property',1,'Houses','Nyumba','Maisons','منازل'),
 ('apartments','property',2,'Apartments','Apartimenti','Appartements','شقق'),
 ('rooms','property',3,'Rooms & studios','Vyumba','Chambres et studios','غرف واستوديوهات'),
 ('land','property',4,'Land & plots','Viwanja na ardhi','Terrains','أراضٍ وقطع'),
 ('commercial-property','property',5,'Commercial property','Majengo ya biashara','Locaux commerciaux','عقارات تجارية'),
 ('short-stay','property',6,'Short stays & holiday rentals','Malazi ya muda mfupi','Locations courte durée','إيجار قصير'),
 ('phones-tablets',null,30,'Phones & tablets','Simu na tableti','Téléphones et tablettes','هواتف وأجهزة لوحية'),
 ('smartphones','phones-tablets',1,'Smartphones','Simu janja','Smartphones','هواتف ذكية'),
 ('basic-phones','phones-tablets',2,'Basic phones','Simu za kawaida','Téléphones classiques','هواتف عادية'),
 ('tablets','phones-tablets',3,'Tablets','Tableti','Tablettes','أجهزة لوحية'),
 ('wearables','phones-tablets',4,'Smartwatches & wearables','Saa janja','Montres connectées','ساعات وأجهزة قابلة للارتداء'),
 ('phone-accessories','phones-tablets',5,'Phone accessories','Vifaa vya simu','Accessoires téléphone','إكسسوارات الهواتف'),
 ('computers',null,40,'Computers & networking','Kompyuta na mitandao','Informatique et réseaux','الكمبيوتر والشبكات'),
 ('laptops','computers',1,'Laptops','Laptop','Ordinateurs portables','لابتوب'),
 ('desktops','computers',2,'Desktop computers','Kompyuta za mezani','Ordinateurs de bureau','كمبيوتر مكتبي'),
 ('monitors-printers','computers',3,'Monitors & printers','Skrini na printa','Écrans et imprimantes','شاشات وطابعات'),
 ('computer-components','computers',4,'Computer parts','Vipuri vya kompyuta','Composants informatiques','قطع كمبيوتر'),
 ('networking','computers',5,'Networking equipment','Vifaa vya mtandao','Équipement réseau','معدات شبكات'),
 ('electronics',null,50,'Electronics','Elektroniki','Électronique','إلكترونيات'),
 ('televisions','electronics',1,'TVs','Runinga','Téléviseurs','تلفزيونات'),
 ('audio','electronics',2,'Audio & speakers','Sauti na spika','Audio et enceintes','صوت وسماعات'),
 ('cameras','electronics',3,'Cameras & photography','Kamera','Appareils photo','كاميرات وتصوير'),
 ('gaming','electronics',4,'Gaming & consoles','Michezo ya video','Jeux vidéo et consoles','ألعاب إلكترونية'),
 ('home-appliances',null,60,'Home appliances','Vifaa vya nyumbani','Électroménager','أجهزة منزلية'),
 ('refrigerators-freezers','home-appliances',1,'Fridges & freezers','Friji na freezer','Réfrigérateurs et congélateurs','ثلاجات وفريزر'),
 ('washing-machines','home-appliances',2,'Washing machines','Mashine za kufulia','Lave-linge','غسالات'),
 ('cookers-ovens','home-appliances',3,'Cookers & ovens','Majiko na oveni','Cuisinières et fours','بوتاجازات وأفران'),
 ('air-conditioners','home-appliances',4,'Air conditioners','Viyoyozi','Climatiseurs','مكيفات'),
 ('small-appliances','home-appliances',5,'Small appliances','Vifaa vidogo','Petit électroménager','أجهزة صغيرة'),
 ('furniture',null,70,'Furniture','Samani','Meubles','أثاث'),
 ('sofas','furniture',1,'Sofas & armchairs','Sofa','Canapés et fauteuils','أرائك وكراسي'),
 ('beds-mattresses','furniture',2,'Beds & mattresses','Vitanda na magodoro','Lits et matelas','أسرة ومراتب'),
 ('wardrobes-storage','furniture',3,'Wardrobes & storage','Makabati','Armoires et rangement','دواليب وتخزين'),
 ('tables-chairs','furniture',4,'Tables & chairs','Meza na viti','Tables et chaises','طاولات وكراسي'),
 ('office-furniture','furniture',5,'Office furniture','Samani za ofisi','Mobilier de bureau','أثاث مكتبي'),
 ('home-garden',null,80,'Home, kitchen & garden','Nyumbani, jikoni na bustani','Maison, cuisine et jardin','المنزل والمطبخ والحديقة'),
 ('kitchenware','home-garden',1,'Kitchenware','Vifaa vya jikoni','Ustensiles de cuisine','أدوات مطبخ'),
 ('home-decor','home-garden',2,'Home décor & lighting','Mapambo na taa','Décoration et éclairage','ديكور وإضاءة'),
 ('garden-outdoor','home-garden',3,'Garden & outdoor','Bustani na nje','Jardin et extérieur','حدائق وخارج المنزل'),
 ('clothing',null,90,'Fashion & clothing','Mavazi','Mode et vêtements','الأزياء والملابس'),
 ('mens-clothing','clothing',1,'Men clothing','Mavazi ya wanaume','Vêtements homme','ملابس رجالي'),
 ('womens-clothing','clothing',2,'Women clothing','Mavazi ya wanawake','Vêtements femme','ملابس حريمي'),
 ('kids-clothing','clothing',3,'Children clothing','Mavazi ya watoto','Vêtements enfants','ملابس أطفال'),
 ('traditional-wear','clothing',4,'Traditional & cultural wear','Mavazi ya asili','Tenues traditionnelles','ملابس تقليدية'),
 ('shoes-bags',null,100,'Shoes, bags & accessories','Viatu na mabegi','Chaussures et sacs','أحذية وحقائب'),
 ('mens-shoes','shoes-bags',1,'Men shoes','Viatu vya wanaume','Chaussures homme','أحذية رجالي'),
 ('womens-shoes','shoes-bags',2,'Women shoes','Viatu vya wanawake','Chaussures femme','أحذية حريمي'),
 ('kids-shoes','shoes-bags',3,'Children shoes','Viatu vya watoto','Chaussures enfants','أحذية أطفال'),
 ('bags-accessories','shoes-bags',4,'Bags & accessories','Mabegi na vifaa','Sacs et accessoires','حقائب وإكسسوارات'),
 ('beauty',null,110,'Health & beauty','Afya na urembo','Santé et beauté','الصحة والجمال'),
 ('skincare','beauty',1,'Skincare','Utunzaji wa ngozi','Soins de la peau','العناية بالبشرة'),
 ('haircare','beauty',2,'Hair care','Utunzaji wa nywele','Soins capillaires','العناية بالشعر'),
 ('makeup','beauty',3,'Makeup','Vipodozi','Maquillage','مكياج'),
 ('perfumes','beauty',4,'Perfumes','Manukato','Parfums','عطور'),
 ('baby-kids',null,120,'Baby & children','Watoto','Bébés et enfants','الأطفال والرضع'),
 ('baby-gear','baby-kids',1,'Baby gear & strollers','Vifaa vya watoto','Équipement bébé','مستلزمات الرضع'),
 ('toys','baby-kids',2,'Toys & games','Vichezeo','Jouets et jeux','ألعاب'),
 ('school-supplies','baby-kids',3,'School supplies','Vifaa vya shule','Fournitures scolaires','مستلزمات مدرسية'),
 ('sports',null,130,'Sports & outdoors','Michezo na nje','Sport et plein air','رياضة وأنشطة خارجية'),
 ('fitness','sports',1,'Fitness equipment','Vifaa vya mazoezi','Équipement fitness','معدات لياقة'),
 ('football','sports',2,'Football equipment','Vifaa vya mpira','Équipement de football','معدات كرة القدم'),
 ('bicycles','sports',3,'Bicycles & cycling','Baiskeli','Vélos et cyclisme','دراجات هوائية'),
 ('tools-building',null,140,'Tools & building materials','Zana na vifaa vya ujenzi','Outils et matériaux','أدوات ومواد بناء'),
 ('power-tools','tools-building',1,'Power tools','Zana za umeme','Outils électriques','أدوات كهربائية'),
 ('hand-tools','tools-building',2,'Hand tools','Zana za mkono','Outils à main','أدوات يدوية'),
 ('building-materials','tools-building',3,'Building materials','Vifaa vya ujenzi','Matériaux de construction','مواد بناء'),
 ('business-equipment',null,150,'Business & industrial equipment','Vifaa vya biashara na viwanda','Équipement professionnel','معدات تجارية وصناعية'),
 ('office-equipment','business-equipment',1,'Office equipment','Vifaa vya ofisi','Équipement de bureau','معدات مكتبية'),
 ('restaurant-equipment','business-equipment',2,'Restaurant & hotel equipment','Vifaa vya hoteli na migahawa','Équipement hôtelier','معدات مطاعم وفنادق'),
 ('generators','business-equipment',3,'Generators & power','Jenereta na umeme','Groupes électrogènes','مولدات وطاقة'),
 ('agriculture',null,160,'Agriculture & farming','Kilimo na ufugaji','Agriculture et élevage','الزراعة وتربية المواشي'),
 ('farm-machinery','agriculture',1,'Farm machinery','Mashine za kilimo','Machines agricoles','آلات زراعية'),
 ('livestock','agriculture',2,'Livestock & poultry','Mifugo na kuku','Bétail et volaille','مواشي ودواجن'),
 ('irrigation','agriculture',3,'Irrigation & supplies','Umwagiliaji','Irrigation et fournitures','ري ومستلزماته'),
 ('pets',null,170,'Pets & pet supplies','Wanyama vipenzi','Animaux et accessoires','حيوانات أليفة ومستلزماتها'),
 ('pet-food','pets',1,'Pet food','Chakula cha wanyama','Nourriture animale','طعام الحيوانات'),
 ('pet-accessories','pets',2,'Pet accessories','Vifaa vya wanyama','Accessoires animaux','إكسسوارات الحيوانات'),
 ('books-stationery',null,180,'Books & stationery','Vitabu na vifaa vya kuandikia','Livres et papeterie','كتب وقرطاسية'),
 ('services',null,190,'Services','Huduma','Services','خدمات'),
 ('repair-services','services',1,'Repair & maintenance','Matengenezo','Réparation et entretien','إصلاح وصيانة'),
 ('moving-delivery','services',2,'Moving & delivery','Usafirishaji','Déménagement et livraison','نقل وتوصيل'),
 ('cleaning-services','services',3,'Cleaning services','Usafi','Nettoyage','خدمات تنظيف'),
 ('events-services','services',4,'Events & photography','Matukio na upigaji picha','Événementiel et photographie','فعاليات وتصوير'),
 ('other',null,200,'Other','Nyingine','Autres','أخرى')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select s.slug,p.id,s.sort_order,jsonb_build_object('en',s.en,'sw',s.sw,'fr',s.fr,'ar',s.ar)
from category_seed s
join public.marketplace_categories p on p.slug=s.parent_slug
where s.parent_slug is not null
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,name_translations=excluded.name_translations;
-- Category-specific structured filters. Additional definitions can be added without app releases.
with defs(category_slug, attribute_key, en, sw, fr, ar, input_type, options, filterable, required, ord) as (
 values
 ('cars','make','Make','Mtengenezaji','Marque','الشركة المصنعة','text','[]'::jsonb,true,false,1),
 ('cars','model','Model','Modeli','Modèle','الموديل','text','[]'::jsonb,true,false,2),
 ('cars','year','Year','Mwaka','Année','سنة الصنع','year','[]'::jsonb,true,false,3),
 ('cars','mileage_km','Mileage (km)','Umbali (km)','Kilométrage (km)','المسافة (كم)','number','[]'::jsonb,true,false,4),
 ('cars','transmission','Transmission','Gearbox','Transmission','ناقل الحركة','select','["Automatic","Manual"]'::jsonb,true,false,5),
 ('cars','fuel','Fuel type','Mafuta','Carburant','نوع الوقود','select','["Petrol","Diesel","Hybrid","Electric"]'::jsonb,true,false,6),
 ('cars','body_type','Body type','Aina ya mwili','Carrosserie','نوع الهيكل','select','["Sedan","Hatchback","SUV","Wagon","Pickup","Van"]'::jsonb,true,false,7),
 ('smartphones','brand','Brand','Chapa','Marque','العلامة التجارية','text','[]'::jsonb,true,false,1),
 ('smartphones','storage_gb','Storage (GB)','Hifadhi (GB)','Stockage (Go)','السعة (GB)','select','["32","64","128","256","512","1024"]'::jsonb,true,false,2),
 ('smartphones','ram_gb','RAM (GB)','RAM (GB)','RAM (Go)','الرام (GB)','select','["2","3","4","6","8","12","16"]'::jsonb,true,false,3),
 ('smartphones','network','Network','Mtandao','Réseau','الشبكة','select','["4G","5G"]'::jsonb,true,false,4),
 ('property','listing_type','For sale or rent','Inauzwa au inapangwa','Vente ou location','بيع أم إيجار','select','["Sale","Rent"]'::jsonb,true,true,1),
 ('property','bedrooms','Bedrooms','Vyumba vya kulala','Chambres','غرف النوم','number','[]'::jsonb,true,false,2),
 ('property','bathrooms','Bathrooms','Bafu','Salles de bain','الحمامات','number','[]'::jsonb,true,false,3),
 ('property','area_m2','Area (m²)','Eneo (m²)','Surface (m²)','المساحة (م²)','number','[]'::jsonb,true,false,4),
 ('property','furnished','Furnished','Ina samani','Meublé','مفروش','boolean','[]'::jsonb,true,false,5),
 ('furniture','material','Material','Nyenzo','Matériau','الخامة','text','[]'::jsonb,true,false,1),
 ('furniture','dimensions','Dimensions','Vipimo','Dimensions','الأبعاد','text','[]'::jsonb,false,false,2),
 ('clothing','size','Size','Ukubwa','Taille','المقاس','select','["XS","S","M","L","XL","XXL","Other"]'::jsonb,true,false,1),
 ('clothing','gender','For','Kwa','Pour','الفئة','select','["Men","Women","Unisex","Children"]'::jsonb,true,false,2),
 ('home-appliances','brand','Brand','Chapa','Marque','العلامة التجارية','text','[]'::jsonb,true,false,1),
 ('home-appliances','energy_rating','Energy rating','Matumizi ya umeme','Classe énergétique','كفاءة الطاقة','text','[]'::jsonb,true,false,2),
 ('vehicle-parts','part_type','Part type','Aina ya kipuri','Type de pièce','نوع القطعة','text','[]'::jsonb,true,false,1),
 ('vehicle-parts','compatible_make_model','Compatible make/model','Gari linalofaa','Compatibilité','الماركة والموديل المتوافق','text','[]'::jsonb,true,false,2)
)
insert into public.marketplace_category_attributes(category_id,attribute_key,label_translations,input_type,options,is_filterable,is_required,sort_order)
select c.id,d.attribute_key,jsonb_build_object('en',d.en,'sw',d.sw,'fr',d.fr,'ar',d.ar),d.input_type,d.options,d.filterable,d.required,d.ord
from defs d join public.marketplace_categories c on c.slug=d.category_slug
on conflict(category_id,attribute_key) do update set
 label_translations=excluded.label_translations,input_type=excluded.input_type,
 options=excluded.options,is_filterable=excluded.is_filterable,
 is_required=excluded.is_required,sort_order=excluded.sort_order;

commit;
