-- Jiji-style Tanzania vehicle and property branches with structured filters.
-- Additive and idempotent; existing listings and categories remain intact.
begin;

with roots as (
  select id, slug from public.marketplace_categories where slug in ('vehicles','property')
), extra(slug,parent_slug,sort_order,en,sw,fr,ar) as (
 values
 ('luxury-cars','vehicles',10,'Luxury cars','Magari ya kifahari','Voitures de luxe','سيارات فاخرة'),
 ('sedans','vehicles',11,'Sedans','Sedan','Berlines','سيدان'),
 ('hatchbacks','vehicles',12,'Hatchbacks','Hatchback','Berlines compactes','هاتشباك'),
 ('sports-cars','vehicles',13,'Sports cars','Magari ya michezo','Voitures sportives','سيارات رياضية'),
 ('classic-cars','vehicles',14,'Classic cars','Magari ya zamani','Voitures classiques','سيارات كلاسيكية'),
 ('electric-vehicles','vehicles',15,'Electric vehicles','Magari ya umeme','Véhicules électriques','سيارات كهربائية'),
 ('buses-microbuses','vehicles',16,'Buses & microbuses','Mabasi na daladala','Bus et minibus','حافلات وميكروباص'),
 ('trucks-trailers','vehicles',17,'Trucks & trailers','Malori na trela','Camions et remorques','شاحنات ومقطورات'),
 ('heavy-machinery','vehicles',18,'Construction & heavy machinery','Mitambo ya ujenzi','Engins de chantier','معدات ثقيلة'),
 ('houses-for-sale','property',10,'Houses for sale','Nyumba za kuuza','Maisons à vendre','منازل للبيع'),
 ('houses-for-rent','property',11,'Houses for rent','Nyumba za kupanga','Maisons à louer','منازل للإيجار'),
 ('apartments-for-sale','property',12,'Apartments for sale','Apartimenti za kuuza','Appartements à vendre','شقق للبيع'),
 ('apartments-for-rent','property',13,'Apartments for rent','Apartimenti za kupanga','Appartements à louer','شقق للإيجار'),
 ('land-for-sale','property',14,'Land & plots for sale','Viwanja vya kuuza','Terrains à vendre','أراضٍ للبيع'),
 ('land-for-rent','property',15,'Land & plots for rent','Viwanja vya kupanga','Terrains à louer','أراضٍ للإيجار'),
 ('commercial-for-sale','property',16,'Commercial property for sale','Majengo ya biashara ya kuuza','Locaux commerciaux à vendre','عقارات تجارية للبيع'),
 ('commercial-for-rent','property',17,'Commercial property for rent','Majengo ya biashara ya kupanga','Locaux commerciaux à louer','عقارات تجارية للإيجار'),
 ('short-stays','property',18,'Short stays & holiday rentals','Malazi ya muda mfupi','Locations courte durée','إقامة قصيرة'),
 ('new-builds','property',19,'New builds','Majengo mapya','Constructions neuves','عقارات جديدة')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select e.slug,r.id,e.sort_order,jsonb_build_object('en',e.en,'sw',e.sw,'fr',e.fr,'ar',e.ar)
from extra e join roots r on r.slug=e.parent_slug
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,name_translations=excluded.name_translations;

with vehicle_categories as (
 select id,slug from public.marketplace_categories
 where slug in ('cars','suvs','pickup-trucks','vans-buses-trucks','motorcycles','three-wheelers',
 'luxury-cars','sedans','hatchbacks','sports-cars','classic-cars','electric-vehicles',
 'buses-microbuses','trucks-trailers','heavy-machinery')
), defs(category_slug,attribute_key,en,sw,fr,ar,input_type,options,filterable,required,ord) as (
 values
 ('cars','make','Make','Mtengenezaji','Marque','الشركة المصنعة','text','[]'::jsonb,true,false,1),
 ('cars','model','Model','Modeli','Modèle','الموديل','text','[]'::jsonb,true,false,2),
 ('cars','year','Year of manufacture','Mwaka wa kutengenezwa','Année de fabrication','سنة الصنع','year','[]'::jsonb,true,false,3),
 ('cars','mileage_km','Mileage (km)','Umbali (km)','Kilométrage (km)','المسافة (كم)','number','[]'::jsonb,true,false,4),
 ('cars','transmission','Transmission','Gia','Transmission','ناقل الحركة','select','["Automatic","Manual","CVT","AMT","Semi-automatic"]'::jsonb,true,false,5),
 ('cars','fuel','Fuel type','Aina ya mafuta','Carburant','نوع الوقود','select','["Petrol","Diesel","Hybrid","Electric","CNG"]'::jsonb,true,false,6),
 ('cars','body_type','Body type','Aina ya mwili','Carrosserie','نوع الهيكل','select','["Sedan","Hatchback","SUV","Wagon","Pickup","Van","Minibus","Bus","Truck","Coupe","Convertible"]'::jsonb,true,false,7),
 ('cars','drivetrain','Drivetrain','Mfumo wa kuendesha','Transmission intégrale','نظام الدفع','select','["FWD","RWD","AWD","4WD","4x4","4x2"]'::jsonb,true,false,8),
 ('cars','engine_cc','Engine capacity (cc)','Ujazo wa injini (cc)','Cylindrée (cc)','سعة المحرك (cc)','number','[]'::jsonb,true,false,9),
 ('cars','registered','Registered in Tanzania','Imesajiliwa Tanzania','Immatriculé en Tanzanie','مسجلة في تنزانيا','boolean','[]'::jsonb,true,false,10),
 ('cars','colour','Colour','Rangi','Couleur','اللون','text','[]'::jsonb,true,false,11),
 ('cars','powertrain_type','Powertrain type','Aina ya mfumo wa nguvu','Type de motorisation','نوع مجموعة الدفع','select','["ICE","Hybrid","Plug-in hybrid","Battery electric"]'::jsonb,true,false,12),
 ('suvs','make','Make','Mtengenezaji','Marque','الشركة المصنعة','text','[]'::jsonb,true,false,1),
 ('suvs','model','Model','Modeli','Modèle','الموديل','text','[]'::jsonb,true,false,2),
 ('suvs','year','Year','Mwaka','Année','سنة الصنع','year','[]'::jsonb,true,false,3),
 ('suvs','mileage_km','Mileage (km)','Umbali (km)','Kilométrage (km)','المسافة (كم)','number','[]'::jsonb,true,false,4),
 ('suvs','transmission','Transmission','Gia','Transmission','ناقل الحركة','select','["Automatic","Manual","CVT","AMT"]'::jsonb,true,false,5),
 ('suvs','fuel','Fuel type','Mafuta','Carburant','نوع الوقود','select','["Petrol","Diesel","Hybrid","Electric"]'::jsonb,true,false,6),
 ('suvs','drivetrain','Drivetrain','Mfumo wa kuendesha','Transmission intégrale','نظام الدفع','select','["FWD","RWD","AWD","4WD","4x4"]'::jsonb,true,false,7),
 ('suvs','colour','Colour','Rangi','Couleur','اللون','text','[]'::jsonb,true,false,8),
 ('suvs','powertrain_type','Powertrain type','Aina ya mfumo wa nguvu','Type de motorisation','نوع مجموعة الدفع','select','["ICE","Hybrid","Plug-in hybrid","Battery electric"]'::jsonb,true,false,9),
 ('suvs','body_type','Body type','Aina ya mwili','Carrosserie','نوع الهيكل','select','["SUV","Crossover"]'::jsonb,true,false,10),
 ('suvs','registered','Registered in Tanzania','Imesajiliwa Tanzania','Immatriculé en Tanzanie','مسجلة في تنزانيا','boolean','[]'::jsonb,true,false,11),
 ('pickup-trucks','make','Make','Mtengenezaji','Marque','الشركة المصنعة','text','[]'::jsonb,true,false,1),
 ('pickup-trucks','model','Model','Modeli','Modèle','الموديل','text','[]'::jsonb,true,false,2),
 ('pickup-trucks','year','Year','Mwaka','Année','سنة الصنع','year','[]'::jsonb,true,false,3),
 ('pickup-trucks','mileage_km','Mileage (km)','Umbali (km)','Kilométrage (km)','المسافة (كم)','number','[]'::jsonb,true,false,4),
 ('pickup-trucks','transmission','Transmission','Gia','Transmission','ناقل الحركة','select','["Automatic","Manual"]'::jsonb,true,false,5),
 ('pickup-trucks','fuel','Fuel type','Mafuta','Carburant','نوع الوقود','select','["Petrol","Diesel"]'::jsonb,true,false,6),
 ('pickup-trucks','engine_cc','Engine capacity (cc)','Ujazo wa injini (cc)','Cylindrée (cc)','سعة المحرك (cc)','number','[]'::jsonb,true,false,7),
 ('pickup-trucks','colour','Colour','Rangi','Couleur','اللون','text','[]'::jsonb,true,false,8),
 ('pickup-trucks','powertrain_type','Powertrain type','Aina ya mfumo wa nguvu','Type de motorisation','نوع مجموعة الدفع','select','["ICE","Hybrid","Plug-in hybrid","Battery electric"]'::jsonb,true,false,9),
 ('pickup-trucks','body_type','Body type','Aina ya mwili','Carrosserie','نوع الهيكل','select','["Pickup"]'::jsonb,true,false,10),
 ('pickup-trucks','drivetrain','Drivetrain','Mfumo wa kuendesha','Transmission intégrale','نظام الدفع','select','["RWD","AWD","4WD","4x4","4x2"]'::jsonb,true,false,11),
 ('pickup-trucks','registered','Registered in Tanzania','Imesajiliwa Tanzania','Immatriculé en Tanzanie','مسجلة في تنزانيا','boolean','[]'::jsonb,true,false,12),
 ('vans-buses-trucks','make','Make','Mtengenezaji','Marque','الشركة المصنعة','text','[]'::jsonb,true,false,1),
 ('vans-buses-trucks','model','Model','Modeli','Modèle','الموديل','text','[]'::jsonb,true,false,2),
 ('vans-buses-trucks','year','Year','Mwaka','Année','سنة الصنع','year','[]'::jsonb,true,false,3),
 ('vans-buses-trucks','mileage_km','Mileage (km)','Umbali (km)','Kilométrage (km)','المسافة (كم)','number','[]'::jsonb,true,false,4),
 ('vans-buses-trucks','fuel','Fuel type','Mafuta','Carburant','نوع الوقود','select','["Diesel","Petrol","Electric"]'::jsonb,true,false,5),
 ('vans-buses-trucks','colour','Colour','Rangi','Couleur','اللون','text','[]'::jsonb,true,false,6),
 ('vans-buses-trucks','powertrain_type','Powertrain type','Aina ya mfumo wa nguvu','Type de motorisation','نوع مجموعة الدفع','select','["ICE","Hybrid","Battery electric"]'::jsonb,true,false,7),
 ('vans-buses-trucks','body_type','Body type','Aina ya mwili','Carrosserie','نوع الهيكل','select','["Van","Minibus","Bus","Truck"]'::jsonb,true,false,8),
 ('vans-buses-trucks','drivetrain','Drivetrain','Mfumo wa kuendesha','Transmission intégrale','نظام الدفع','select','["RWD","AWD","4WD","4x2","6x4"]'::jsonb,true,false,9),
 ('vans-buses-trucks','registered','Registered in Tanzania','Imesajiliwa Tanzania','Immatriculé en Tanzanie','مسجلة في تنزانيا','boolean','[]'::jsonb,true,false,10),
 ('motorcycles','make','Make','Mtengenezaji','Marque','الشركة المصنعة','text','[]'::jsonb,true,false,1),
 ('motorcycles','model','Model','Modeli','Modèle','الموديل','text','[]'::jsonb,true,false,2),
 ('motorcycles','year','Year','Mwaka','Année','سنة الصنع','year','[]'::jsonb,true,false,3),
 ('motorcycles','mileage_km','Mileage (km)','Umbali (km)','Kilométrage (km)','المسافة (كم)','number','[]'::jsonb,true,false,4),
 ('motorcycles','engine_cc','Engine capacity (cc)','Ujazo wa injini (cc)','Cylindrée (cc)','سعة المحرك (cc)','number','[]'::jsonb,true,false,5),
 ('motorcycles','fuel','Fuel type','Mafuta','Carburant','نوع الوقود','select','["Petrol","Electric"]'::jsonb,true,false,6),
 ('motorcycles','colour','Colour','Rangi','Couleur','اللون','text','[]'::jsonb,true,false,7),
 ('property','property_type','Property type','Aina ya mali','Type de bien','نوع العقار','select','["Apartment","House","Villa","Bungalow","Studio apartment","Bedsitter","Block of flats","Chalet","Condo","Duplex","Farm house","Maisonette","Mansion","Mini flat","Penthouse","Room & parlour","Shared apartment","Townhouse / terrace","Land","Commercial building","Shop","Office","Warehouse","Room / studio","Other"]'::jsonb,true,false,1),
 ('property','listing_type','For sale or rent','Inauzwa au inapangwa','Vente ou location','بيع أم إيجار','select','["For sale","For rent","Short stay"]'::jsonb,true,true,2),
 ('property','bedrooms','Bedrooms','Vyumba vya kulala','Chambres','غرف النوم','number','[]'::jsonb,true,false,3),
 ('property','bathrooms','Bathrooms','Bafu','Salles de bain','الحمامات','number','[]'::jsonb,true,false,4),
 ('property','area_m2','Property size (m²)','Eneo (m²)','Surface (m²)','المساحة (م²)','number','[]'::jsonb,true,false,5),
 ('property','furnished','Furnished','Ina samani','Meublé','مفروش','select','["Furnished","Unfurnished","Partly furnished"]'::jsonb,true,false,6),
 ('property','facilities','Facilities & amenities','Vifaa na huduma','Équipements','المرافق والخدمات','multiselect','["24-hour electricity","Air conditioning","Balcony","Dining area","Hot water","Backup generator","CCTV","Elevator / lift","En-suite bathroom","Fitted kitchen","Gym","Parking","Pre-paid meter","Security","Swimming pool","TV","Wardrobe","Wi-Fi","Water supply"]'::jsonb,true,false,7),
 ('property','ownership','Ownership / title','Umiliki','Titre de propriété','الملكية / سند الملكية','select','["Freehold","Leasehold","Title deed available","Customary","Not specified"]'::jsonb,true,false,8),
 ('property','floor','Floor','Ghorofa','Étage','الطابق','number','[]'::jsonb,true,false,9),
 ('property','land_size_m2','Land / plot size (m²)','Ukubwa wa kiwanja (m²)','Superficie du terrain (m²)','مساحة الأرض (م²)','number','[]'::jsonb,true,false,10),
 ('property','land_use','Land use','Matumizi ya ardhi','Usage du terrain','استخدام الأرض','select','["Residential","Commercial","Agricultural","Industrial","Mixed use","Other"]'::jsonb,true,false,11),
 ('property','title_status','Title / ownership document status','Hali ya hati ya umiliki','Statut du titre de propriété','حالة سند الملكية','select','["Title deed available","Offer letter","Leasehold","Customary","Application in progress","Not specified"]'::jsonb,true,false,12),
 ('property','zoning','Zoning / permitted use','Matumizi yaliyoruhusiwa','Zonage / usage autorisé','التصنيف التنظيمي','text','[]'::jsonb,true,false,13),
 ('property','road_access','Road access','Ufikiaji wa barabara','Accès routier','الوصول إلى الطريق','select','["Tarmac road","Gravel road","Dirt road","No direct road access"]'::jsonb,true,false,14),
 ('property','plot_frontage_m','Plot frontage (m)','Upana wa mbele wa kiwanja (m)','Façade du terrain (m)','واجهة الأرض (م)','number','[]'::jsonb,true,false,15),
 ('property','utilities','Available utilities','Huduma zilizopo','Réseaux disponibles','المرافق المتاحة','multiselect','["Electricity","Water","Sewerage","Internet","Street lighting","Drainage","Gas"]'::jsonb,true,false,16)
)
insert into public.marketplace_category_attributes(category_id,attribute_key,label_translations,input_type,options,is_filterable,is_required,sort_order)
select c.id,d.attribute_key,jsonb_build_object('en',d.en,'sw',d.sw,'fr',d.fr,'ar',d.ar),d.input_type,d.options,d.filterable,d.required,d.ord
from defs d join public.marketplace_categories c on c.slug=d.category_slug
on conflict(category_id,attribute_key) do update set
 label_translations=excluded.label_translations,input_type=excluded.input_type,
 options=excluded.options,is_filterable=excluded.is_filterable,
 is_required=excluded.is_required,sort_order=excluded.sort_order;

-- Add Jiji-style vehicle filters and Tanzania-specific land due-diligence fields.
insert into public.marketplace_category_attributes(
  category_id,attribute_key,label_translations,input_type,options,
  is_filterable,is_required,sort_order
)
select c.id,d.attribute_key,jsonb_build_object('en',d.en,'sw',d.sw,'fr',d.fr,'ar',d.ar),
       d.input_type,d.options,true,false,d.sort_order
from public.marketplace_categories c
cross join (values
  ('drivetrain','Drivetrain','Mfumo wa kuendesha','Transmission','نظام الدفع','select','["FWD","RWD","4WD","AWD","2WD"]'::jsonb,10),
  ('registered','Registered in Tanzania','Imesajiliwa Tanzania','Immatriculé en Tanzanie','مسجلة في تنزانيا','select','["Registered","Not registered","Import pending"]'::jsonb,11),
  ('colour','Colour','Rangi','Couleur','اللون','text','[]'::jsonb,12),
  ('powertrain_type','Powertrain type','Aina ya mfumo wa nguvu','Type de motorisation','نوع منظومة الدفع','select','["Petrol","Diesel","Hybrid","Plug-in hybrid","Electric","LPG"]'::jsonb,13)
) as d(attribute_key,en,sw,fr,ar,input_type,options,sort_order)
where c.slug='cars'
on conflict(category_id,attribute_key) do nothing;

insert into public.marketplace_category_attributes(
  category_id,attribute_key,label_translations,input_type,options,
  is_filterable,is_required,sort_order
)
select c.id,d.attribute_key,jsonb_build_object('en',d.en,'sw',d.sw,'fr',d.fr,'ar',d.ar),
       d.input_type,d.options,true,false,d.sort_order
from public.marketplace_categories c
cross join (values
  ('land_size_m2','Land size (m²)','Ukubwa wa kiwanja (m²)','Superficie du terrain (m²)','مساحة الأرض (م²)','number','[]'::jsonb,10),
  ('land_use','Land use','Matumizi ya ardhi','Usage du terrain','استخدام الأرض','select','["Residential","Commercial","Agricultural","Industrial","Mixed use"]'::jsonb,11),
  ('title_status','Title / document status','Hali ya hati','Statut du titre / document','حالة سند الملكية / المستندات','select','["Title deed available","Offer letter","Customary ownership","Leasehold","Not specified"]'::jsonb,12),
  ('zoning','Zoning / permitted use','Matumizi yanayoruhusiwa','Zonage / usage autorisé','التصنيف التنظيمي / الاستخدام المسموح','text','[]'::jsonb,13),
  ('road_access','Road access','Ufikiaji wa barabara','Accès routier','الوصول إلى الطريق','select','["Paved road","Gravel road","Unpaved road","No direct access"]'::jsonb,14),
  ('frontage_m','Road frontage (m)','Upana wa mbele (m)','Façade sur route (m)','واجهة الطريق (م)','number','[]'::jsonb,15),
  ('utilities','Utilities available','Huduma zilizopo','Raccordements disponibles','الخدمات المتاحة','multiselect','["Electricity","Water","Sewage","Internet","Street lighting"]'::jsonb,16)
) as d(attribute_key,en,sw,fr,ar,input_type,options,sort_order)
where c.slug='property'
on conflict(category_id,attribute_key) do nothing;

-- Reuse the correct filter schema on every browse branch, not just the parent
-- Cars/Property categories. Existing specialized definitions take precedence.
insert into public.marketplace_category_attributes(
  category_id,attribute_key,label_translations,input_type,options,
  is_filterable,is_required,sort_order
)
select target.id, template.attribute_key, template.label_translations,
       template.input_type, template.options, template.is_filterable,
       template.is_required, template.sort_order
from public.marketplace_categories source
join public.marketplace_category_attributes template on template.category_id=source.id
join public.marketplace_categories target on target.slug in (
  'luxury-cars','sedans','hatchbacks','sports-cars','classic-cars',
  'electric-vehicles','buses-microbuses','trucks-trailers','heavy-machinery'
)
where source.slug='cars'
on conflict(category_id,attribute_key) do nothing;

insert into public.marketplace_category_attributes(
  category_id,attribute_key,label_translations,input_type,options,
  is_filterable,is_required,sort_order
)
select target.id, template.attribute_key, template.label_translations,
       template.input_type, template.options, template.is_filterable,
       template.is_required, template.sort_order
from public.marketplace_categories source
join public.marketplace_category_attributes template on template.category_id=source.id
join public.marketplace_categories target on target.slug='three-wheelers'
where source.slug='motorcycles'
on conflict(category_id,attribute_key) do nothing;

insert into public.marketplace_category_attributes(
  category_id,attribute_key,label_translations,input_type,options,
  is_filterable,is_required,sort_order
)
select target.id, template.attribute_key, template.label_translations,
       template.input_type, template.options, template.is_filterable,
       template.is_required, template.sort_order
from public.marketplace_categories source
join public.marketplace_category_attributes template on template.category_id=source.id
join public.marketplace_categories target on target.slug in (
  'houses-for-sale','houses-for-rent','apartments-for-sale',
  'apartments-for-rent','land-for-sale','land-for-rent',
  'commercial-for-sale','commercial-for-rent','short-stays',
  'new-builds','rooms-studios'
)
where source.slug='property'
on conflict(category_id,attribute_key) do nothing;

commit;
