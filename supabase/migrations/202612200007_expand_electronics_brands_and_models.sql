-- Expand Tanzania-relevant electronics taxonomy with brand and product-family levels.
-- Idempotent and additive; existing listings and category IDs remain untouched.
begin;

with nodes(slug,parent_slug,sort_order,en,sw,fr,ar) as (values
('samsung','smartphones',1,'Samsung','Samsung','Samsung','سامسونج'),
('apple','smartphones',2,'Apple iPhone','Apple iPhone','Apple iPhone','آيفون'),
('huawei','smartphones',3,'Huawei','Huawei','Huawei','هواوي'),
('xiaomi','smartphones',4,'Xiaomi / Redmi','Xiaomi / Redmi','Xiaomi / Redmi','شاومي / ريدمي'),
('tecno','smartphones',5,'Tecno','Tecno','Tecno','تكنو'),
('infinix','smartphones',6,'Infinix','Infinix','Infinix','إنفينيكس'),
('oppo','smartphones',7,'OPPO','OPPO','OPPO','أوبو'),
('vivo','smartphones',8,'Vivo','Vivo','Vivo','فيفو'),
('realme','smartphones',9,'Realme','Realme','Realme','ريلمي'),
('oneplus','smartphones',10,'OnePlus','OnePlus','OnePlus','ون بلس'),
('galaxy-s','samsung',1,'Galaxy S series','Mfululizo wa Galaxy S','Série Galaxy S','سلسلة Galaxy S'),
('galaxy-a','samsung',2,'Galaxy A series','Mfululizo wa Galaxy A','Série Galaxy A','سلسلة Galaxy A'),
('galaxy-z','samsung',3,'Galaxy Z foldables','Galaxy Z zinazokunjika','Galaxy Z pliables','Galaxy Z القابلة للطي'),
('galaxy-m','samsung',4,'Galaxy M series','Mfululizo wa Galaxy M','Série Galaxy M','سلسلة Galaxy M'),
('iphone-pro','apple',1,'iPhone Pro','iPhone Pro','iPhone Pro','آيفون برو'),
('iphone-standard','apple',2,'iPhone standard','iPhone kawaida','iPhone standard','آيفون العادي'),
('iphone-se','apple',3,'iPhone SE','iPhone SE','iPhone SE','آيفون SE'),
('redmi-note','xiaomi',1,'Redmi Note','Redmi Note','Redmi Note','ريدمي نوت'),
('redmi-number','xiaomi',2,'Redmi number series','Redmi mfululizo wa namba','Redmi série numérique','ريدمي سلسلة الأرقام'),
('tecno-spark','tecno',1,'Spark series','Mfululizo wa Spark','Série Spark','سلسلة سبارك'),
('tecno-camon','tecno',2,'Camon series','Mfululizo wa Camon','Série Camon','سلسلة كامون'),
('tecno-phantom','tecno',3,'Phantom series','Mfululizo wa Phantom','Série Phantom','سلسلة فانتوم'),
('infinix-hot','infinix',1,'Hot series','Mfululizo wa Hot','Série Hot','سلسلة هوت'),
('infinix-note','infinix',2,'Note series','Mfululizo wa Note','Série Note','سلسلة نوت'),
('infinix-zero','infinix',3,'Zero series','Mfululizo wa Zero','Série Zero','سلسلة زيرو'),
('laptop-hp','laptops',1,'HP','HP','HP','إتش بي'),
('laptop-dell','laptops',2,'Dell','Dell','Dell','ديل'),
('laptop-lenovo','laptops',3,'Lenovo','Lenovo','Lenovo','لينوفو'),
('laptop-apple','laptops',4,'Apple MacBook','Apple MacBook','Apple MacBook','أبل ماك بوك'),
('laptop-asus','laptops',5,'ASUS','ASUS','ASUS','أسوس'),
('laptop-acer','laptops',6,'Acer','Acer','Acer','أيسر'),
('laptop-huawei','laptops',7,'Huawei','Huawei','Huawei','هواوي'),
('laptop-hp-pavilion','laptop-hp',1,'Pavilion','Pavilion','Pavilion','بافيليون'),
('laptop-hp-elitebook','laptop-hp',2,'EliteBook','EliteBook','EliteBook','إليت بوك'),
('laptop-dell-latitude','laptop-dell',1,'Latitude','Latitude','Latitude','لاتيتيود'),
('laptop-dell-inspiron','laptop-dell',2,'Inspiron','Inspiron','Inspiron','إنسبايرون'),
('laptop-lenovo-thinkpad','laptop-lenovo',1,'ThinkPad','ThinkPad','ThinkPad','ثينك باد'),
('laptop-lenovo-ideapad','laptop-lenovo',2,'IdeaPad','IdeaPad','IdeaPad','آيديا باد'),
('macbook-air','laptop-apple',1,'MacBook Air','MacBook Air','MacBook Air','ماك بوك إير'),
('macbook-pro','laptop-apple',2,'MacBook Pro','MacBook Pro','MacBook Pro','ماك بوك برو'),
('tv-samsung','televisions',1,'Samsung TVs','Runinga za Samsung','TV Samsung','تلفزيونات سامسونج'),
('tv-lg','televisions',2,'LG TVs','Runinga za LG','TV LG','تلفزيونات إل جي'),
('tv-tcl','televisions',3,'TCL TVs','Runinga za TCL','TV TCL','تلفزيونات تي سي إل'),
('tv-hisense','televisions',4,'Hisense TVs','Runinga za Hisense','TV Hisense','تلفزيونات هايسنس'),
('tv-sony','televisions',5,'Sony TVs','Runinga za Sony','TV Sony','تلفزيونات سوني'),
('tv-vision-plus','televisions',6,'Vision Plus TVs','Runinga za Vision Plus','TV Vision Plus','تلفزيونات فيجن بلس'),
('tv-smart','tv-samsung',1,'Smart TV','Smart TV','Smart TV','سمارت تي في'),
('tv-qled','tv-samsung',2,'QLED / Neo QLED','QLED / Neo QLED','QLED / Neo QLED','كيو ليد'),
('tv-oled','tv-lg',1,'OLED','OLED','OLED','أوليد'),
('camera-canon','cameras',1,'Canon','Canon','Canon','كانون'),
('camera-nikon','cameras',2,'Nikon','Nikon','Nikon','نيكون'),
('camera-sony','cameras',3,'Sony','Sony','Sony','سوني'),
('camera-fujifilm','cameras',4,'Fujifilm','Fujifilm','Fujifilm','فوجي فيلم'),
('camera-panasonic','cameras',5,'Panasonic','Panasonic','Panasonic','باناسونيك'),
('camera-gopro','cameras',6,'GoPro / action cameras','GoPro / kamera za vitendo','GoPro / caméras sport','جو برو وكاميرات الحركة'),
('canon-eos-dslr','camera-canon',1,'EOS DSLR','EOS DSLR','EOS DSLR','كانون DSLR'),
('canon-eos-mirrorless','camera-canon',2,'EOS mirrorless','EOS mirrorless','EOS hybrides','كانون ميرورليس'),
('sony-alpha','camera-sony',1,'Alpha mirrorless','Alpha mirrorless','Alpha hybrides','سوني ألفا'),
('nikon-z','camera-nikon',1,'Nikon Z mirrorless','Nikon Z mirrorless','Nikon Z hybrides','نيكون Z'),
('audio-headphones','audio',1,'Headphones & earbuds','Headphones na earbuds','Casques et écouteurs','سماعات رأس وأذن'),
('audio-speakers','audio',2,'Speakers & sound systems','Spika na mifumo ya sauti','Enceintes et systèmes audio','سماعات وأنظمة صوت'),
('gaming-playstation','gaming',1,'PlayStation','PlayStation','PlayStation','بلايستيشن'),
('gaming-xbox','gaming',2,'Xbox','Xbox','Xbox','إكس بوكس'),
('gaming-nintendo','gaming',3,'Nintendo','Nintendo','Nintendo','نينتندو'),
('gaming-pc','gaming',4,'Gaming PCs & accessories','Kompyuta za michezo','PC et accessoires gaming','كمبيوتر وأدوات ألعاب')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select n.slug,p.id,n.sort_order,jsonb_build_object('en',n.en,'sw',n.sw,'fr',n.fr,'ar',n.ar)
from nodes n join public.marketplace_categories p on p.slug=n.parent_slug
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,name_translations=excluded.name_translations;

-- Run a second pass so rows whose parents were created by the first pass are inserted.
with nodes(slug,parent_slug,sort_order,en,sw,fr,ar) as (values
('samsung','smartphones',1,'Samsung','Samsung','Samsung','سامسونج'),
('apple','smartphones',2,'Apple iPhone','Apple iPhone','Apple iPhone','آيفون'),
('huawei','smartphones',3,'Huawei','Huawei','Huawei','هواوي'),
('xiaomi','smartphones',4,'Xiaomi / Redmi','Xiaomi / Redmi','Xiaomi / Redmi','شاومي / ريدمي'),
('tecno','smartphones',5,'Tecno','Tecno','Tecno','تكنو'),
('infinix','smartphones',6,'Infinix','Infinix','Infinix','إنفينيكس'),
('oppo','smartphones',7,'OPPO','OPPO','OPPO','أوبو'),
('vivo','smartphones',8,'Vivo','Vivo','Vivo','فيفو'),
('realme','smartphones',9,'Realme','Realme','Realme','ريلمي'),
('oneplus','smartphones',10,'OnePlus','OnePlus','OnePlus','ون بلس'),
('galaxy-s','samsung',1,'Galaxy S series','Mfululizo wa Galaxy S','Série Galaxy S','سلسلة Galaxy S'),
('galaxy-a','samsung',2,'Galaxy A series','Mfululizo wa Galaxy A','Série Galaxy A','سلسلة Galaxy A'),
('galaxy-z','samsung',3,'Galaxy Z foldables','Galaxy Z zinazokunjika','Galaxy Z pliables','Galaxy Z القابلة للطي'),
('galaxy-m','samsung',4,'Galaxy M series','Mfululizo wa Galaxy M','Série Galaxy M','سلسلة Galaxy M'),
('iphone-pro','apple',1,'iPhone Pro','iPhone Pro','iPhone Pro','آيفون برو'),
('iphone-standard','apple',2,'iPhone standard','iPhone kawaida','iPhone standard','آيفون العادي'),
('iphone-se','apple',3,'iPhone SE','iPhone SE','iPhone SE','آيفون SE'),
('redmi-note','xiaomi',1,'Redmi Note','Redmi Note','Redmi Note','ريدمي نوت'),
('redmi-number','xiaomi',2,'Redmi number series','Redmi mfululizo wa namba','Redmi série numérique','ريدمي سلسلة الأرقام'),
('tecno-spark','tecno',1,'Spark series','Mfululizo wa Spark','Série Spark','سلسلة سبارك'),
('tecno-camon','tecno',2,'Camon series','Mfululizo wa Camon','Série Camon','سلسلة كامون'),
('tecno-phantom','tecno',3,'Phantom series','Mfululizo wa Phantom','Série Phantom','سلسلة فانتوم'),
('infinix-hot','infinix',1,'Hot series','Mfululizo wa Hot','Série Hot','سلسلة هوت'),
('infinix-note','infinix',2,'Note series','Mfululizo wa Note','Série Note','سلسلة نوت'),
('infinix-zero','infinix',3,'Zero series','Mfululizo wa Zero','Série Zero','سلسلة زيرو'),
('laptop-hp','laptops',1,'HP','HP','HP','إتش بي'),
('laptop-dell','laptops',2,'Dell','Dell','Dell','ديل'),
('laptop-lenovo','laptops',3,'Lenovo','Lenovo','Lenovo','لينوفو'),
('laptop-apple','laptops',4,'Apple MacBook','Apple MacBook','Apple MacBook','أبل ماك بوك'),
('laptop-asus','laptops',5,'ASUS','ASUS','ASUS','أسوس'),
('laptop-acer','laptops',6,'Acer','Acer','Acer','أيسر'),
('laptop-huawei','laptops',7,'Huawei','Huawei','Huawei','هواوي'),
('laptop-hp-pavilion','laptop-hp',1,'Pavilion','Pavilion','Pavilion','بافيليون'),
('laptop-hp-elitebook','laptop-hp',2,'EliteBook','EliteBook','EliteBook','إليت بوك'),
('laptop-dell-latitude','laptop-dell',1,'Latitude','Latitude','Latitude','لاتيتيود'),
('laptop-dell-inspiron','laptop-dell',2,'Inspiron','Inspiron','Inspiron','إنسبايرون'),
('laptop-lenovo-thinkpad','laptop-lenovo',1,'ThinkPad','ThinkPad','ThinkPad','ثينك باد'),
('laptop-lenovo-ideapad','laptop-lenovo',2,'IdeaPad','IdeaPad','IdeaPad','آيديا باد'),
('macbook-air','laptop-apple',1,'MacBook Air','MacBook Air','MacBook Air','ماك بوك إير'),
('macbook-pro','laptop-apple',2,'MacBook Pro','MacBook Pro','MacBook Pro','ماك بوك برو'),
('tv-samsung','televisions',1,'Samsung TVs','Runinga za Samsung','TV Samsung','تلفزيونات سامسونج'),
('tv-lg','televisions',2,'LG TVs','Runinga za LG','TV LG','تلفزيونات إل جي'),
('tv-tcl','televisions',3,'TCL TVs','Runinga za TCL','TV TCL','تلفزيونات تي سي إل'),
('tv-hisense','televisions',4,'Hisense TVs','Runinga za Hisense','TV Hisense','تلفزيونات هايسنس'),
('tv-sony','televisions',5,'Sony TVs','Runinga za Sony','TV Sony','تلفزيونات سوني'),
('tv-vision-plus','televisions',6,'Vision Plus TVs','Runinga za Vision Plus','TV Vision Plus','تلفزيونات فيجن بلس'),
('tv-smart','tv-samsung',1,'Smart TV','Smart TV','Smart TV','سمارت تي في'),
('tv-qled','tv-samsung',2,'QLED / Neo QLED','QLED / Neo QLED','QLED / Neo QLED','كيو ليد'),
('tv-oled','tv-lg',1,'OLED','OLED','OLED','أوليد'),
('camera-canon','cameras',1,'Canon','Canon','Canon','كانون'),
('camera-nikon','cameras',2,'Nikon','Nikon','Nikon','نيكون'),
('camera-sony','cameras',3,'Sony','Sony','Sony','سوني'),
('camera-fujifilm','cameras',4,'Fujifilm','Fujifilm','Fujifilm','فوجي فيلم'),
('camera-panasonic','cameras',5,'Panasonic','Panasonic','Panasonic','باناسونيك'),
('camera-gopro','cameras',6,'GoPro / action cameras','GoPro / kamera za vitendo','GoPro / caméras sport','جو برو وكاميرات الحركة'),
('canon-eos-dslr','camera-canon',1,'EOS DSLR','EOS DSLR','EOS DSLR','كانون DSLR'),
('canon-eos-mirrorless','camera-canon',2,'EOS mirrorless','EOS mirrorless','EOS hybrides','كانون ميرورليس'),
('sony-alpha','camera-sony',1,'Alpha mirrorless','Alpha mirrorless','Alpha hybrides','سوني ألفا'),
('nikon-z','camera-nikon',1,'Nikon Z mirrorless','Nikon Z mirrorless','Nikon Z hybrides','نيكون Z'),
('audio-headphones','audio',1,'Headphones & earbuds','Headphones na earbuds','Casques et écouteurs','سماعات رأس وأذن'),
('audio-speakers','audio',2,'Speakers & sound systems','Spika na mifumo ya sauti','Enceintes et systèmes audio','سماعات وأنظمة صوت'),
('gaming-playstation','gaming',1,'PlayStation','PlayStation','PlayStation','بلايستيشن'),
('gaming-xbox','gaming',2,'Xbox','Xbox','Xbox','إكس بوكس'),
('gaming-nintendo','gaming',3,'Nintendo','Nintendo','Nintendo','نينتندو'),
('gaming-pc','gaming',4,'Gaming PCs & accessories','Kompyuta za michezo','PC et accessoires gaming','كمبيوتر وأدوات ألعاب')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select n.slug,p.id,n.sort_order,jsonb_build_object('en',n.en,'sw',n.sw,'fr',n.fr,'ar',n.ar)
from nodes n join public.marketplace_categories p on p.slug=n.parent_slug
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,name_translations=excluded.name_translations;


-- Insert the next level after all brand and product-family parents exist.
with families(slug,parent_slug,sort_order,en,sw,fr,ar) as (values
('galaxy-s-ultra','galaxy-s',1,'Galaxy S Ultra','Galaxy S Ultra','Galaxy S Ultra','جالاكسي S ألترا'),
('galaxy-s-plus','galaxy-s',2,'Galaxy S Plus','Galaxy S Plus','Galaxy S Plus','جالاكسي S بلس'),
('galaxy-s-base','galaxy-s',3,'Galaxy S','Galaxy S','Galaxy S','جالاكسي S'),
('galaxy-a5x','galaxy-a',1,'Galaxy A5x','Galaxy A5x','Galaxy A5x','جالاكسي A5x'),
('galaxy-a3x','galaxy-a',2,'Galaxy A3x','Galaxy A3x','Galaxy A3x','جالاكسي A3x'),
('galaxy-z-fold','galaxy-z',1,'Galaxy Z Fold','Galaxy Z Fold','Galaxy Z Fold','جالاكسي زد فولد'),
('galaxy-z-flip','galaxy-z',2,'Galaxy Z Flip','Galaxy Z Flip','Galaxy Z Flip','جالاكسي زد فليب'),
('iphone-pro-max','iphone-pro',1,'iPhone Pro Max','iPhone Pro Max','iPhone Pro Max','آيفون برو ماكس'),
('iphone-pro-regular','iphone-pro',2,'iPhone Pro','iPhone Pro','iPhone Pro','آيفون برو'),
('iphone-plus','iphone-standard',1,'iPhone Plus','iPhone Plus','iPhone Plus','آيفون بلس'),
('iphone-base','iphone-standard',2,'iPhone standard','iPhone kawaida','iPhone standard','آيفون العادي'),
('redmi-note-pro','redmi-note',1,'Redmi Note Pro','Redmi Note Pro','Redmi Note Pro','ريدمي نوت برو'),
('redmi-note-standard','redmi-note',2,'Redmi Note','Redmi Note','Redmi Note','ريدمي نوت'),
('spark-go','tecno-spark',1,'Spark Go','Spark Go','Spark Go','سبارك جو'),
('spark-pro','tecno-spark',2,'Spark Pro','Spark Pro','Spark Pro','سبارك برو'),
('camon-pro','tecno-camon',1,'Camon Pro','Camon Pro','Camon Pro','كامون برو'),
('camon-standard','tecno-camon',2,'Camon','Camon','Camon','كامون'),
('hot-pro','infinix-hot',1,'Hot Pro','Hot Pro','Hot Pro','هوت برو'),
('note-pro','infinix-note',1,'Note Pro','Note Pro','Note Pro','نوت برو'),
('hp-probook','laptop-hp',3,'ProBook','ProBook','ProBook','برو بوك'),
('hp-omen','laptop-hp',4,'OMEN','OMEN','OMEN','أومن'),
('dell-xps','laptop-dell',3,'XPS','XPS','XPS','إكس بي إس'),
('dell-vostro','laptop-dell',4,'Vostro','Vostro','Vostro','فوسترو'),
('lenovo-yoga','laptop-lenovo',3,'Yoga','Yoga','Yoga','يوجا'),
('lenovo-legion','laptop-lenovo',4,'Legion','Legion','Legion','ليجن'),
('asus-vivobook','laptop-asus',1,'VivoBook','VivoBook','VivoBook','فيفو بوك'),
('asus-zenbook','laptop-asus',2,'ZenBook','ZenBook','ZenBook','زين بوك'),
('acer-aspire','laptop-acer',1,'Aspire','Aspire','Aspire','أسباير'),
('acer-nitro','laptop-acer',2,'Nitro','Nitro','Nitro','نيترو'),
('macbook-air-m','macbook-air',1,'MacBook Air M series','MacBook Air M series','MacBook Air M','ماك بوك إير M'),
('macbook-pro-m','macbook-pro',1,'MacBook Pro M series','MacBook Pro M series','MacBook Pro M','ماك بوك برو M'),
('tv-samsung-crystal','tv-samsung',3,'Crystal UHD','Crystal UHD','Crystal UHD','كريستال UHD'),
('tv-lg-nanocell','tv-lg',1,'NanoCell','NanoCell','NanoCell','نانو سيل'),
('tv-tcl-qled','tv-tcl',1,'TCL QLED','TCL QLED','TCL QLED','تي سي إل QLED'),
('tv-hisense-uled','tv-hisense',1,'Hisense ULED','Hisense ULED','Hisense ULED','هايسنس ULED'),
('canon-eos-r','canon-eos-mirrorless',1,'EOS R series','EOS R series','Série EOS R','كانون EOS R'),
('canon-eos-5d','canon-eos-dslr',1,'EOS 5D series','EOS 5D series','Série EOS 5D','كانون EOS 5D'),
('sony-alpha-a7','sony-alpha',1,'Alpha A7 series','Alpha A7 series','Série Alpha A7','سوني ألفا A7'),
('sony-alpha-a6','sony-alpha',2,'Alpha A6 series','Alpha A6 series','Série Alpha A6','سوني ألفا A6'),
('nikon-z5','nikon-z',1,'Nikon Z5 series','Nikon Z5 series','Série Nikon Z5','نيكون Z5'),
('nikon-z6','nikon-z',2,'Nikon Z6 series','Nikon Z6 series','Série Nikon Z6','نيكون Z6')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select f.slug,p.id,f.sort_order,jsonb_build_object('en',f.en,'sw',f.sw,'fr',f.fr,'ar',f.ar)
from families f join public.marketplace_categories p on p.slug=f.parent_slug
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,name_translations=excluded.name_translations;

-- Resolve the final nested model-family level (for example MacBook M-series).
with families(slug,parent_slug,sort_order,en,sw,fr,ar) as (values
('galaxy-s-ultra','galaxy-s',1,'Galaxy S Ultra','Galaxy S Ultra','Galaxy S Ultra','جالاكسي S ألترا'),
('galaxy-s-plus','galaxy-s',2,'Galaxy S Plus','Galaxy S Plus','Galaxy S Plus','جالاكسي S بلس'),
('galaxy-s-base','galaxy-s',3,'Galaxy S','Galaxy S','Galaxy S','جالاكسي S'),
('galaxy-a5x','galaxy-a',1,'Galaxy A5x','Galaxy A5x','Galaxy A5x','جالاكسي A5x'),
('galaxy-a3x','galaxy-a',2,'Galaxy A3x','Galaxy A3x','Galaxy A3x','جالاكسي A3x'),
('galaxy-z-fold','galaxy-z',1,'Galaxy Z Fold','Galaxy Z Fold','Galaxy Z Fold','جالاكسي زد فولد'),
('galaxy-z-flip','galaxy-z',2,'Galaxy Z Flip','Galaxy Z Flip','Galaxy Z Flip','جالاكسي زد فليب'),
('iphone-pro-max','iphone-pro',1,'iPhone Pro Max','iPhone Pro Max','iPhone Pro Max','آيفون برو ماكس'),
('iphone-pro-regular','iphone-pro',2,'iPhone Pro','iPhone Pro','iPhone Pro','آيفون برو'),
('iphone-plus','iphone-standard',1,'iPhone Plus','iPhone Plus','iPhone Plus','آيفون بلس'),
('iphone-base','iphone-standard',2,'iPhone standard','iPhone kawaida','iPhone standard','آيفون العادي'),
('redmi-note-pro','redmi-note',1,'Redmi Note Pro','Redmi Note Pro','Redmi Note Pro','ريدمي نوت برو'),
('redmi-note-standard','redmi-note',2,'Redmi Note','Redmi Note','Redmi Note','ريدمي نوت'),
('spark-go','tecno-spark',1,'Spark Go','Spark Go','Spark Go','سبارك جو'),
('spark-pro','tecno-spark',2,'Spark Pro','Spark Pro','Spark Pro','سبارك برو'),
('camon-pro','tecno-camon',1,'Camon Pro','Camon Pro','Camon Pro','كامون برو'),
('camon-standard','tecno-camon',2,'Camon','Camon','Camon','كامون'),
('hot-pro','infinix-hot',1,'Hot Pro','Hot Pro','Hot Pro','هوت برو'),
('note-pro','infinix-note',1,'Note Pro','Note Pro','Note Pro','نوت برو'),
('hp-probook','laptop-hp',3,'ProBook','ProBook','ProBook','برو بوك'),
('hp-omen','laptop-hp',4,'OMEN','OMEN','OMEN','أومن'),
('dell-xps','laptop-dell',3,'XPS','XPS','XPS','إكس بي إس'),
('dell-vostro','laptop-dell',4,'Vostro','Vostro','Vostro','فوسترو'),
('lenovo-yoga','laptop-lenovo',3,'Yoga','Yoga','Yoga','يوجا'),
('lenovo-legion','laptop-lenovo',4,'Legion','Legion','Legion','ليجن'),
('asus-vivobook','laptop-asus',1,'VivoBook','VivoBook','VivoBook','فيفو بوك'),
('asus-zenbook','laptop-asus',2,'ZenBook','ZenBook','ZenBook','زين بوك'),
('acer-aspire','laptop-acer',1,'Aspire','Aspire','Aspire','أسباير'),
('acer-nitro','laptop-acer',2,'Nitro','Nitro','Nitro','نيترو'),
('macbook-air-m','macbook-air',1,'MacBook Air M series','MacBook Air M series','MacBook Air M','ماك بوك إير M'),
('macbook-pro-m','macbook-pro',1,'MacBook Pro M series','MacBook Pro M series','MacBook Pro M','ماك بوك برو M'),
('tv-samsung-crystal','tv-samsung',3,'Crystal UHD','Crystal UHD','Crystal UHD','كريستال UHD'),
('tv-lg-nanocell','tv-lg',1,'NanoCell','NanoCell','NanoCell','نانو سيل'),
('tv-tcl-qled','tv-tcl',1,'TCL QLED','TCL QLED','TCL QLED','تي سي إل QLED'),
('tv-hisense-uled','tv-hisense',1,'Hisense ULED','Hisense ULED','Hisense ULED','هايسنس ULED'),
('canon-eos-r','canon-eos-mirrorless',1,'EOS R series','EOS R series','Série EOS R','كانون EOS R'),
('canon-eos-5d','canon-eos-dslr',1,'EOS 5D series','EOS 5D series','Série EOS 5D','كانون EOS 5D'),
('sony-alpha-a7','sony-alpha',1,'Alpha A7 series','Alpha A7 series','Série Alpha A7','سوني ألفا A7'),
('sony-alpha-a6','sony-alpha',2,'Alpha A6 series','Alpha A6 series','Série Alpha A6','سوني ألفا A6'),
('nikon-z5','nikon-z',1,'Nikon Z5 series','Nikon Z5 series','Série Nikon Z5','نيكون Z5'),
('nikon-z6','nikon-z',2,'Nikon Z6 series','Nikon Z6 series','Série Nikon Z6','نيكون Z6')
)
insert into public.marketplace_categories(slug,parent_id,sort_order,name_translations)
select f.slug,p.id,f.sort_order,jsonb_build_object('en',f.en,'sw',f.sw,'fr',f.fr,'ar',f.ar)
from families f join public.marketplace_categories p on p.slug=f.parent_slug
on conflict(slug) do update set parent_id=excluded.parent_id,sort_order=excluded.sort_order,name_translations=excluded.name_translations;

-- Fail atomically if any seeded node still has an unresolved parent.
do $guard$
begin
  if exists (
    select 1
    from (select slug, parent_slug from (values
      ('galaxy-s-ultra','galaxy-s'),('galaxy-s-plus','galaxy-s'),('galaxy-s-base','galaxy-s'),
      ('galaxy-a5x','galaxy-a'),('galaxy-a3x','galaxy-a'),('galaxy-z-fold','galaxy-z'),('galaxy-z-flip','galaxy-z'),
      ('iphone-pro-max','iphone-pro'),('iphone-pro-regular','iphone-pro'),('iphone-plus','iphone-standard'),('iphone-base','iphone-standard'),
      ('redmi-note-pro','redmi-note'),('redmi-note-standard','redmi-note'),('spark-go','tecno-spark'),('spark-pro','tecno-spark'),
      ('camon-pro','tecno-camon'),('camon-standard','tecno-camon'),('hot-pro','infinix-hot'),('note-pro','infinix-note'),
      ('hp-probook','laptop-hp'),('hp-omen','laptop-hp'),('dell-xps','laptop-dell'),('dell-vostro','laptop-dell'),
      ('lenovo-yoga','laptop-lenovo'),('lenovo-legion','laptop-lenovo'),('asus-vivobook','laptop-asus'),('asus-zenbook','laptop-asus'),
      ('acer-aspire','laptop-acer'),('acer-nitro','laptop-acer'),('macbook-air-m','macbook-air'),('macbook-pro-m','macbook-pro'),
      ('tv-samsung-crystal','tv-samsung'),('tv-lg-nanocell','tv-lg'),('tv-tcl-qled','tv-tcl'),('tv-hisense-uled','tv-hisense'),
      ('canon-eos-r','canon-eos-mirrorless'),('canon-eos-5d','canon-eos-dslr'),('sony-alpha-a7','sony-alpha'),('sony-alpha-a6','sony-alpha'),
      ('nikon-z5','nikon-z'),('nikon-z6','nikon-z')
    ) as unresolved(slug,parent_slug)) u
    left join public.marketplace_categories c on c.slug=u.slug
    left join public.marketplace_categories p on p.slug=u.parent_slug
    where c.id is null or p.id is null
  ) then
    raise exception 'Electronics taxonomy seed contains unresolved category parents';
  end if;
end $guard$;

commit;
