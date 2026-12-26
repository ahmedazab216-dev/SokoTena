-- Add missing Jiji Tanzania-style discovery branches without duplicating
-- existing SokoLink categories or touching existing products and category paths.
begin;

with roots(slug, sort_order, en, sw, fr, ar) as (
  values
    ('jobs', 185, 'Jobs', 'Ajira', 'Emplois', 'وظائف'),
    ('seeking-work-cvs', 186, 'Seeking Work & CVs', 'Kutafuta kazi na CV', 'Recherche d’emploi et CV', 'باحثون عن عمل وسير ذاتية'),
    ('leisure-activities', 187, 'Leisure & Activities', 'Burudani na shughuli', 'Loisirs et activités', 'الترفيه والأنشطة')
)
insert into public.marketplace_categories(slug, parent_id, sort_order, name_translations, is_active)
select slug, null, sort_order,
       jsonb_build_object('en',en,'sw',sw,'fr',fr,'ar',ar), true
from roots
on conflict(slug) do update
set name_translations=excluded.name_translations, sort_order=excluded.sort_order, is_active=true;

with nodes(slug,parent_slug,sort_order,en,sw,fr,ar) as (
 values
 -- Jobs
 ('jobs-full-time','jobs',1,'Full-time jobs','Ajira za muda wote','Emplois à temps plein','وظائف بدوام كامل'),
 ('jobs-part-time','jobs',2,'Part-time jobs','Ajira za muda mfupi','Emplois à temps partiel','وظائف بدوام جزئي'),
 ('jobs-contract','jobs',3,'Contract jobs','Ajira za mikataba','Emplois contractuels','وظائف بعقود'),
 ('jobs-temporary','jobs',4,'Temporary jobs','Ajira za muda','Emplois temporaires','وظائف مؤقتة'),
 ('jobs-internships','jobs',5,'Internships','Mafunzo kwa vitendo','Stages','تدريب عملي'),
 ('jobs-remote','jobs',6,'Remote jobs','Kazi za mbali','Emplois à distance','وظائف عن بُعد'),
 ('jobs-hospitality','jobs',7,'Hospitality & tourism','Hoteli na utalii','Hôtellerie et tourisme','الضيافة والسياحة'),
 ('jobs-sales','jobs',8,'Sales & marketing','Mauzo na masoko','Ventes et marketing','المبيعات والتسويق'),
 ('jobs-drivers','jobs',9,'Drivers & transport','Madereva na usafirishaji','Chauffeurs et transport','السائقون والنقل'),
 ('jobs-construction','jobs',10,'Construction & engineering','Ujenzi na uhandisi','Construction et ingénierie','البناء والهندسة'),
 ('jobs-it','jobs',11,'IT & software','Teknolojia na programu','Informatique et logiciels','تقنية المعلومات والبرمجيات'),
 ('jobs-admin','jobs',12,'Administration & office','Utawala na ofisi','Administration et bureau','الإدارة والمكاتب'),
 ('jobs-finance','jobs',13,'Finance & accounting','Fedha na uhasibu','Finance et comptabilité','المالية والمحاسبة'),
 ('jobs-healthcare','jobs',14,'Healthcare','Huduma za afya','Santé','الرعاية الصحية'),
 ('jobs-education','jobs',15,'Education','Elimu','Éducation','التعليم'),
 ('jobs-manufacturing','jobs',16,'Manufacturing','Viwanda','Industrie','التصنيع'),
 ('jobs-security','jobs',17,'Security','Ulinzi','Sécurité','الأمن'),
 ('jobs-domestic','jobs',18,'Domestic work','Kazi za nyumbani','Services domestiques','العمل المنزلي'),
 -- Seeking work and CVs
 ('cv-general','seeking-work-cvs',1,'CVs & resumes','Wasifu na CV','CV et curriculum vitae','السير الذاتية'),
 ('cv-drivers','seeking-work-cvs',2,'Drivers seeking work','Madereva wanaotafuta kazi','Chauffeurs en recherche d’emploi','سائقون يبحثون عن عمل'),
 ('cv-sales','seeking-work-cvs',3,'Sales & marketing','Mauzo na masoko','Ventes et marketing','المبيعات والتسويق'),
 ('cv-it','seeking-work-cvs',4,'IT & technology','Teknolojia ya habari','Informatique et technologie','تقنية المعلومات'),
 ('cv-admin','seeking-work-cvs',5,'Administration & office','Utawala na ofisi','Administration et bureau','الإدارة والمكاتب'),
 ('cv-hospitality','seeking-work-cvs',6,'Hospitality & catering','Hoteli na upishi','Hôtellerie et restauration','الضيافة والتموين'),
 ('cv-trades','seeking-work-cvs',7,'Skilled trades','Ufundi stadi','Métiers spécialisés','الحرف الماهرة'),
 ('cv-healthcare','seeking-work-cvs',8,'Healthcare','Huduma za afya','Santé','الرعاية الصحية'),
 ('cv-education','seeking-work-cvs',9,'Education','Elimu','Éducation','التعليم'),
 ('cv-domestic','seeking-work-cvs',10,'Domestic services','Huduma za nyumbani','Services domestiques','الخدمات المنزلية'),
 -- Leisure and activities
 ('leisure-sports','leisure-activities',1,'Sports equipment','Vifaa vya michezo','Équipement sportif','معدات رياضية'),
 ('leisure-gym','leisure-activities',2,'Gym & fitness','Gym na mazoezi','Gym et fitness','الصالات واللياقة'),
 ('leisure-camping','leisure-activities',3,'Camping & hiking','Kambi na matembezi','Camping et randonnée','التخييم والمشي'),
 ('leisure-musical-instruments','leisure-activities',4,'Musical instruments','Vyombo vya muziki','Instruments de musique','آلات موسيقية'),
 ('leisure-books-games','leisure-activities',5,'Books & board games','Vitabu na michezo ya mezani','Livres et jeux de société','كتب وألعاب الطاولة'),
 ('leisure-arts-crafts','leisure-activities',6,'Arts & crafts','Sanaa na kazi za mikono','Arts et artisanat','الفنون والحرف'),
 ('leisure-collectibles','leisure-activities',7,'Collectibles & antiques','Vitu vya kukusanya na vya kale','Collections et antiquités','المقتنيات والتحف'),
 ('leisure-events','leisure-activities',8,'Events & entertainment','Matukio na burudani','Événements et divertissement','الفعاليات والترفيه'),
 ('leisure-personal-mobility','leisure-activities',9,'Personal mobility','Usafiri binafsi','Mobilité personnelle','وسائل التنقل الشخصية'),
 -- Phones and tablets
 ('phones-power-banks','phones-tablets',20,'Power banks','Betri za akiba','Batteries externes','بطاريات متنقلة'),
 ('phones-chargers','phones-tablets',21,'Chargers & power adapters','Chaja na adapta','Chargeurs et adaptateurs','الشواحن والمحولات'),
 ('phones-cases','phones-tablets',22,'Phone cases & covers','Vifuniko vya simu','Étuis et coques','أغطية الهواتف'),
 ('phones-batteries','phones-tablets',23,'Phone batteries','Betri za simu','Batteries de téléphone','بطاريات الهواتف'),
 ('phones-stands','phones-tablets',24,'Phone stands & holders','Vishikio vya simu','Supports de téléphone','حوامل الهواتف'),
 -- Home and garden
 ('home-lighting','home-garden',20,'Lighting','Taa na mwangaza','Éclairage','الإضاءة'),
 ('home-storage','home-garden',21,'Storage & organization','Uhifadhi na mpangilio','Rangement et organisation','التخزين والتنظيم'),
 ('home-accessories','home-garden',22,'Home accessories','Vifaa vya nyumbani','Accessoires de maison','إكسسوارات المنزل'),
 ('home-household-chemicals','home-garden',23,'Household chemicals','Kemikali za nyumbani','Produits ménagers','مواد التنظيف المنزلية'),
 ('home-garden-supplies','home-garden',24,'Garden supplies','Vifaa vya bustani','Fournitures de jardin','مستلزمات الحدائق'),
 -- Fashion and beauty
 ('fashion-men','clothing',20,'Men clothing','Nguo za wanaume','Vêtements pour hommes','ملابس رجالية'),
 ('fashion-women','clothing',21,'Women clothing','Nguo za wanawake','Vêtements pour femmes','ملابس نسائية'),
 ('fashion-children','clothing',22,'Children clothing','Nguo za watoto','Vêtements pour enfants','ملابس أطفال'),
 ('fashion-traditional','clothing',23,'Traditional wear','Mavazi ya jadi','Vêtements traditionnels','ملابس تقليدية'),
 ('fashion-workwear','clothing',24,'Workwear','Nguo za kazi','Vêtements de travail','ملابس العمل'),
 ('beauty-skincare','beauty',20,'Skincare','Utunzaji wa ngozi','Soins de la peau','العناية بالبشرة'),
 ('beauty-makeup','beauty',21,'Makeup','Vipodozi','Maquillage','المكياج'),
 ('beauty-haircare','beauty',22,'Hair care','Utunzaji wa nywele','Soins capillaires','العناية بالشعر'),
 ('beauty-personal-care','beauty',23,'Personal care','Utunzaji binafsi','Soins personnels','العناية الشخصية'),
 ('beauty-fragrances','beauty',24,'Fragrances','Manukato','Parfums','العطور'),
 ('beauty-salon-equipment','beauty',25,'Salon & beauty equipment','Vifaa vya saluni','Équipement de salon et beauté','معدات الصالونات والتجميل'),
 -- Baby and children
 ('kids-strollers','baby-kids',20,'Strollers & prams','Mabehewa ya watoto','Poussettes','عربات الأطفال'),
 ('kids-car-seats','baby-kids',21,'Child car seats','Viti vya watoto vya gari','Sièges auto pour enfants','مقاعد سيارات للأطفال'),
 ('kids-feeding','baby-kids',22,'Feeding & nursing','Kulisha na kunyonyesha','Alimentation et allaitement','الرضاعة والتغذية'),
 ('kids-toys','baby-kids',23,'Toys & games','Vichezeo na michezo','Jouets et jeux','الألعاب'),
 ('kids-furniture','baby-kids',24,'Children furniture','Samani za watoto','Mobilier pour enfants','أثاث الأطفال'),
 -- Agriculture and food
 ('agri-farm-machinery','agriculture',20,'Farm machinery','Mashine za kilimo','Machines agricoles','آلات زراعية'),
 ('agri-irrigation','agriculture',21,'Irrigation & water systems','Umwagiliaji na mifumo ya maji','Irrigation et systèmes d’eau','الري وأنظمة المياه'),
 ('agri-livestock-poultry','agriculture',22,'Livestock & poultry','Mifugo na kuku','Bétail et volaille','الماشية والدواجن'),
 ('agri-seeds-fertilizers','agriculture',23,'Seeds & fertilizers','Mbegu na mbolea','Semences et engrais','البذور والأسمدة'),
 ('agri-animal-feed','agriculture',24,'Animal feed','Chakula cha mifugo','Aliments pour animaux','أعلاف الحيوانات'),
 ('agri-farm-tools','agriculture',25,'Farm tools & supplies','Zana na vifaa vya kilimo','Outils et fournitures agricoles','أدوات ومستلزمات الزراعة'),
 ('agri-food-produce','agriculture',26,'Food & produce','Chakula na mazao','Aliments et produits agricoles','الأغذية والمنتجات الزراعية'),
 -- Pets
 ('pets-food','pets',20,'Pet food','Chakula cha wanyama','Nourriture pour animaux','طعام الحيوانات الأليفة'),
 ('pets-accessories','pets',21,'Pet accessories','Vifaa vya wanyama','Accessoires pour animaux','إكسسوارات الحيوانات'),
 ('pets-housing','pets',22,'Animal housing','Makazi ya wanyama','Abri pour animaux','مساكن الحيوانات'),
 -- Business and commercial
 ('business-medical','business-equipment',20,'Medical equipment & supplies','Vifaa na bidhaa za matibabu','Équipement et fournitures médicaux','معدات ومستلزمات طبية'),
 ('business-manufacturing','business-equipment',21,'Manufacturing equipment','Vifaa vya viwanda','Équipement de fabrication','معدات التصنيع'),
 ('business-retail','business-equipment',22,'Retail & store equipment','Vifaa vya maduka','Équipement de magasin','معدات المتاجر'),
 ('business-restaurant','business-equipment',23,'Restaurant & catering equipment','Vifaa vya migahawa na upishi','Équipement de restauration','معدات المطاعم والتموين'),
 ('business-office','business-equipment',24,'Office & stationery equipment','Vifaa vya ofisi na vifaa vya kuandikia','Équipement de bureau et papeterie','معدات المكاتب والقرطاسية'),
 ('business-safety','business-equipment',25,'Safety & protective equipment','Vifaa vya usalama na kinga','Équipement de sécurité et protection','معدات السلامة والحماية'),
 ('business-printing','business-equipment',26,'Printing & graphics equipment','Vifaa vya uchapishaji na michoro','Équipement d’impression et graphisme','معدات الطباعة والرسوم'),
 ('business-stage','business-equipment',27,'Stage & event equipment','Vifaa vya jukwaa na matukio','Équipement de scène et événementiel','معدات المسرح والفعاليات'),
 -- Repair and construction
 ('tools-electrical','tools-building',20,'Electrical equipment & supplies','Vifaa vya umeme','Équipement et fournitures électriques','معدات ومستلزمات كهربائية'),
 ('tools-plumbing','tools-building',21,'Plumbing & water systems','Mabomba na mifumo ya maji','Plomberie et systèmes d’eau','السباكة وأنظمة المياه'),
 ('tools-roofing','tools-building',22,'Roofing','Paa na vifaa vya kuezekea','Toiture','مواد التسقيف'),
 ('tools-cement-blocks','tools-building',23,'Cement & blocks','Saruji na matofali','Ciment et blocs','الإسمنت والبلوك'),
 ('tools-doors-windows','tools-building',24,'Doors & windows','Milango na madirisha','Portes et fenêtres','الأبواب والنوافذ'),
 ('tools-tiles','tools-building',25,'Tiles & flooring','Vigae na sakafu','Carrelage et revêtements','البلاط والأرضيات'),
 ('tools-paint','tools-building',26,'Paint & finishing','Rangi na umaliziaji','Peinture et finition','الدهانات والتشطيبات'),
 ('tools-welding','tools-building',27,'Welding machinery','Mashine za kulehemu','Machines de soudage','معدات اللحام'),
 ('tools-generators','tools-building',28,'Generators & compressors','Jenereta na compressor','Groupes électrogènes et compresseurs','المولدات والضواغط'),
 ('tools-solar','tools-building',29,'Solar & renewable energy','Nishati ya jua na jadidifu','Énergie solaire et renouvelable','الطاقة الشمسية والمتجددة'),
 -- Services
 ('services-auto','services',20,'Auto services','Huduma za magari','Services automobiles','خدمات السيارات'),
 ('services-repair','services',21,'Repair services','Huduma za matengenezo','Services de réparation','خدمات الإصلاح'),
 ('services-construction','services',22,'Building & trades services','Huduma za ujenzi na ufundi','Construction et artisanat','خدمات البناء والحرف'),
 ('services-computer','services',23,'Computer & IT services','Huduma za kompyuta na IT','Services informatiques','خدمات الحاسوب وتقنية المعلومات'),
 ('services-cleaning','services',24,'Cleaning services','Huduma za usafi','Services de nettoyage','خدمات التنظيف'),
 ('services-logistics','services',25,'Logistics & delivery','Usafirishaji na uwasilishaji','Logistique et livraison','الخدمات اللوجستية والتوصيل'),
 ('services-legal','services',26,'Legal services','Huduma za kisheria','Services juridiques','الخدمات القانونية'),
 ('services-accounting','services',27,'Accounting & tax services','Uhasibu na kodi','Comptabilité et fiscalité','خدمات المحاسبة والضرائب'),
 ('services-recruitment','services',28,'Recruitment services','Huduma za ajira','Services de recrutement','خدمات التوظيف'),
 ('services-rental','services',29,'Rental services','Huduma za kukodisha','Services de location','خدمات التأجير'),
 ('services-travel','services',30,'Travel & tours','Safari na utalii','Voyages et circuits','السفر والجولات'),
 ('services-classes','services',31,'Classes & courses','Madarasa na kozi','Cours et formations','الدروس والدورات'),
 ('services-photography','services',32,'Photography & video','Picha na video','Photographie et vidéo','التصوير والفيديو'),
 ('services-catering','services',33,'Catering & event services','Huduma za upishi na matukio','Restauration et événements','خدمات التموين والفعاليات'),
 ('services-landscaping','services',34,'Landscaping & gardening','Mandhari na bustani','Paysagisme et jardinage','تنسيق الحدائق')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations,is_active)
select n.slug,p.id,n.sort_order,
       jsonb_build_object('en',n.en,'sw',n.sw,'fr',n.fr,'ar',n.ar),true
from nodes n
join public.marketplace_categories p on p.slug=n.parent_slug
on conflict(slug) do update
set parent_id=excluded.parent_id,sort_order=excluded.sort_order,
    name_translations=excluded.name_translations,is_active=true;

commit;
