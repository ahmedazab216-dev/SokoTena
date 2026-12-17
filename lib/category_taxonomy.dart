/// Curated, editable category suggestions for the Tanzania marketplace.
/// Suggestions are deliberately local and deterministic; sellers can still type
/// a make/model that is not in the catalogue. AI drafts remain advisory only.
class MarketplaceCategoryTaxonomy {
  // Canonical keys used by marketplace_category_attributes and products.attributes.
  static const String vehicleMakeAttributeKey = 'make';
  static const String vehicleFuelAttributeKey = 'fuel';

  static String brandAttributeKeyFor(String category) =>
      category == 'Vehicles' || category == 'Motorcycles & Scooters'
          ? vehicleMakeAttributeKey
          : 'brand';

  static const Map<String, List<String>> subcategories = {
    'Vehicles': ['Cars','Luxury cars','SUVs','Sedans','Hatchbacks','Pickup trucks','Vans','Buses & microbuses','Trucks & trailers','Motorcycles & scooters','Three-wheelers','Construction & heavy machinery','Vehicle parts & accessories','Tyres & wheels','Vehicle services','Other vehicles'],
    'Real Estate': ['Houses for sale','Houses for rent','Apartments for sale','Apartments for rent','Rooms & studios','Land & plots for sale','Land & plots for rent','Commercial property for sale','Commercial property for rent','Short stays & holiday rentals','New builds'],
    'Property': ['Houses for sale','Houses for rent','Apartments for sale','Apartments for rent','Rooms & studios','Land & plots for sale','Land & plots for rent','Commercial property for sale','Commercial property for rent','Short stays & holiday rentals','New builds'],
    'Motorcycles & Scooters': ['Motorcycles','Scooters','Three-wheelers','Electric motorcycles','Motorcycle parts'],
    'Car Parts & Accessories': ['Engine & mechanical','Body parts','Tyres & wheels','Interior accessories','Audio & electronics','Lights','Batteries'],
    'Bicycles': ['Mountain bikes','Road bikes','City bikes','Kids bicycles','Electric bicycles','Bicycle parts'],
    'Phones & Tablets': ['Smartphones','Feature phones','Tablets','Smartwatches','Phone accessories'],
    'Computers & Accessories': ['Laptops','Desktop computers','Monitors','Printers','Computer parts','Networking'],
    'TVs & Audio': ['Televisions','Speakers','Home theatre','Headphones','Receivers'],
    'Cameras & Photography': ['Digital cameras','Lenses','Video cameras','Tripods & lighting','Accessories'],
    'Video Games & Consoles': ['PlayStation','Xbox','Nintendo','Gaming PCs','Games & accessories'],
    'Home Appliances': ['Refrigerators','Freezers','Washing machines','Cookers','Microwaves','Air conditioners','Small appliances'],
    'Furniture': ['Sofas','Beds','Wardrobes','Dining sets','Office furniture','Tables','Chairs'],
    'Home & Garden': ['Home décor','Garden tools','Outdoor furniture','Lighting','Storage'],
    'Kitchen & Dining': ['Cookware','Kitchen appliances','Dining sets','Utensils','Water filters'],
    'Clothing': ['Men clothing','Women clothing','Children clothing','Traditional wear','Workwear'],
    'Shoes': ['Men shoes','Women shoes','Children shoes','Sports shoes','Safety shoes'],
    'Bags & Accessories': ['Backpacks','Handbags','Travel bags','Wallets','Belts','Accessories'],
    'Watches & Jewellery': ['Wristwatches','Smartwatches','Jewellery','Sunglasses'],
    'Baby & Kids': ['Baby gear','Strollers','Car seats','Feeding','Children furniture'],
    'Toys & Games': ['Educational toys','Outdoor toys','Board games','Electronic toys'],
    'Sports & Outdoors': ['Fitness equipment','Camping','Football','Cycling','Outdoor gear'],
    'Tools & Equipment': ['Power tools','Hand tools','Workshop equipment','Generators','Compressors'],
    'Building Materials': ['Cement & blocks','Roofing','Doors & windows','Tiles','Plumbing','Electrical'],
    'Books & Stationery': ['Textbooks','Fiction','Office stationery','School supplies'],
    'Musical Instruments': ['Keyboards','Guitars','Drums','Sound equipment'],
    'Business & Industrial Equipment': ['Office equipment','Commercial machines','Refrigeration','Generators'],
    'Agriculture & Farming': ['Farm machinery','Irrigation','Livestock equipment','Seeds & supplies'],
    'Pets & Pet Supplies': ['Pets','Pet food','Pet accessories','Animal housing'],
    'Health & Beauty': ['Beauty devices','Hair care','Skincare','Personal care'],
    'Collectibles & Antiques': ['Art','Coins','Antiques','Collectibles'],
    'Other': ['Other items'],
  };

  static const List<String> vehicleMakes = [
    'Toyota','Honda','Mitsubishi','Nissan','Suzuki','Subaru','Mazda','Mercedes-Benz','BMW','Volkswagen','Hyundai','Kia','Ford','Isuzu','Land Rover','Lexus','Peugeot','Volvo','Tata','Mahindra','Hino','Scania','Yamaha','Bajaj','TVS','KTM',
  ];

  static const Map<String, List<String>> vehicleModels = {
    'Toyota': ['Passo','Vitz','Yaris','Corolla','Axio','Fielder','Harrier','RAV4','Land Cruiser','Prado','Hilux','Noah','Voxy','Alphard','Wish','Premio','Allion','IST','Raum','Sienta','Probox','Hiace','Fortuner','Rush','Aqua','C-HR'],
    'Honda': ['Fit','Jazz','CR-V','Vezel','Civic','Accord','Freed','Stepwgn','Grace','Shuttle','Insight','HR-V'],
    'Mitsubishi': ['Pajero','Outlander','RVR','ASX','Lancer','L200','Delica','Canter','Rosa'],
    'Nissan': ['Note','X-Trail','Dualis','Juke','Qashqai','Serena','Tiida','March','Navara','Patrol','Wingroad','AD Van'],
    'Suzuki': ['Swift','Alto','Escudo','Vitara','Jimny','Every','Wagon R','Carry','SX4'],
    'Subaru': ['Forester','Impreza','Legacy','Outback','XV','Crosstrek'],
    'Mazda': ['Demio','Mazda 2','Mazda 3','CX-3','CX-5','CX-7','Bongo','BT-50'],
    'Mercedes-Benz': ['C-Class','E-Class','S-Class','GLA','GLC','GLE','Sprinter'],
    'BMW': ['1 Series','3 Series','5 Series','X1','X3','X5'],
    'Volkswagen': ['Golf','Polo','Passat','Tiguan','Touareg','Transporter'],
    'Hyundai': ['i10','i20','i30','Accent','Elantra','Tucson','Santa Fe','Starex'],
    'Kia': ['Picanto','Rio','Cerato','Sportage','Sorento','Carnival'],
    'Ford': ['Ranger','Everest','Escape','Focus','Fiesta','Transit'],
    'Isuzu': ['D-Max','MU-X','Elf','N-Series','F-Series'],
    'Land Rover': ['Defender','Discovery','Freelander','Range Rover Evoque','Range Rover Sport'],
    'Lexus': ['IS','ES','GS','RX','NX','LX'],
    'Peugeot': ['206','207','308','3008','Partner'],
    'Volvo': ['XC40','XC60','XC90','S60','S90'],
    'Tata': ['Safari','Nexon','Harrier','Xenon'],
    'Mahindra': ['Scorpio','Pik Up','Thar','XUV500'],
    'Yamaha': ['FZ','FZS','YZF-R15','MT-07','XTZ','NMAX'],
    'Bajaj': ['Boxer','Pulsar','CT100','Platina','RE'],
    'TVS': ['HLX','Apache','Star','NTORQ'],
    'KTM': ['Duke 200','Duke 390','Adventure'],
  };

  static const Map<String, List<String>> brands = {
    'Phones & Tablets': ['Apple','Samsung','Tecno','Infinix','Xiaomi','Redmi','Oppo','Vivo','Huawei','Nokia','Google Pixel','OnePlus','Itel','Realme'],
    'Phones & tablets': ['Apple','Samsung','Tecno','Infinix','Xiaomi','Redmi','Oppo','Vivo','Huawei','Nokia','Google Pixel','OnePlus','Itel','Realme'],
    'Computers & Accessories': ['Apple','HP','Dell','Lenovo','Asus','Acer','Microsoft','MSI','Toshiba','Samsung'],
    'TVs & Audio': ['Samsung','LG','Sony','Hisense','TCL','Skyworth','JBL','Bose','Panasonic','Toshiba'],
    'Cameras & Photography': ['Canon','Nikon','Sony','Fujifilm','Panasonic','GoPro','DJI'],
    'Home Appliances': ['Samsung','LG','Hisense','Haier','Whirlpool','Bosch','Midea','TCL','Von','Ramtons'],
    'Vehicles': vehicleMakes,
    'Real Estate': [],
    'Property': [],
    'Motorcycles & Scooters': vehicleMakes,
    'Car Parts & Accessories': vehicleMakes,
    'Bicycles': ['Giant','Trek','Specialized','Cannondale','Scott','Phoenix','Other'],
  };

  /// Normalizes both database slugs and seller-entered labels to the same key.
  static String slugFor(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll('&', 'and')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+
    if (category == 'Vehicles' || category == 'Motorcycles & Scooters' || category == 'Car Parts & Accessories') {
      return vehicleModels[brand] ?? const [];
    }
    const commonModels = <String, List<String>>{
      'Phones & Tablets': ['iPhone 13','iPhone 14','iPhone 15','iPhone 16','Galaxy S22','Galaxy S23','Galaxy S24','Galaxy A15','Galaxy A25','Galaxy A55','Redmi Note 13','Tecno Camon 30','Infinix Note 40'],
      'Phones & tablets': ['iPhone 13','iPhone 14','iPhone 15','iPhone 16','Galaxy S22','Galaxy S23','Galaxy S24','Galaxy A15','Galaxy A25','Galaxy A55','Redmi Note 13','Tecno Camon 30','Infinix Note 40'],
      'Computers & Accessories': ['MacBook Air','MacBook Pro','ThinkPad','Latitude','Pavilion','EliteBook','Inspiron','Vostro','Aspire','IdeaPad'],
      'TVs & Audio': ['4K Smart TV','Android TV','OLED TV','Bluetooth speaker','Soundbar','Home theatre'],
      'Home Appliances': ['Double-door fridge','Chest freezer','Front-load washer','Top-load washer','Inverter AC','Microwave oven'],
    };
    return commonModels[category] ?? const [];
  }

  static String label(String key, String language) {
    const translations = <String, Map<String, String>>{
      'Subcategory': {'sw':'Kategoria ndogo','fr':'Sous-catégorie','ar':'الفئة الفرعية'},
      'Property type': {'sw':'Aina ya mali','fr':'Type de bien','ar':'نوع العقار'},
      'Sale or rent': {'sw':'Uuzaji au upangishaji','fr':'Vente ou location','ar':'بيع أم إيجار'},
      'Bedrooms': {'sw':'Vyumba vya kulala','fr':'Chambres','ar':'غرف النوم'},
      'Bathrooms': {'sw':'Bafu','fr':'Salles de bain','ar':'الحمامات'},
      'Area (m²)': {'sw':'Eneo (m²)','fr':'Surface (m²)','ar':'المساحة (م²)'},
      'Furnished': {'sw':'Ina samani','fr':'Meublé','ar':'مفروش'},
      'Ownership': {'sw':'Umiliki','fr':'Propriété','ar':'الملكية'},
      'Floor': {'sw':'Ghorofa','fr':'Étage','ar':'الطابق'},

      'Brand / make': {'sw':'Chapa / kampuni','fr':'Marque / constructeur','ar':'العلامة التجارية / الشركة المصنعة'},
      'Model': {'sw':'Muundo / modeli','fr':'Modèle','ar':'الموديل'},
      'Year': {'sw':'Mwaka','fr':'Année','ar':'سنة الصنع'},
      'Vehicle type': {'sw':'Aina ya gari','fr':'Type de véhicule','ar':'نوع المركبة'},
      'Transmission': {'sw':'Gia ya kuhamisha nguvu','fr':'Transmission','ar':'ناقل الحركة'},
      'Fuel type': {'sw':'Aina ya mafuta','fr':'Carburant','ar':'نوع الوقود'},
      'Condition': {'sw':'Hali','fr':'État','ar':'الحالة'},
      'Body type': {'sw':'Aina ya mwili','fr':'Carrosserie','ar':'نوع الهيكل'},
      'Mileage (km)': {'sw':'Umbali (km)','fr':'Kilométrage (km)','ar':'المسافة المقطوعة (كم)'},
      'Engine capacity (cc)': {'sw':'Ujazo wa injini (cc)','fr':'Cylindrée (cc)','ar':'سعة المحرك (cc)'},
      'Drivetrain': {'sw':'Mfumo wa kuendesha','fr':'Transmission intégrale','ar':'نظام الدفع'},
      'Registered in Tanzania': {'sw':'Imesajiliwa Tanzania','fr':'Immatriculé en Tanzanie','ar':'مسجلة في تنزانيا'},
      'Facilities & amenities': {'sw':'Vifaa na huduma','fr':'Équipements et services','ar':'المرافق والخدمات'},
      'Powertrain type': {'sw':'Aina ya mfumo wa nguvu','fr':'Type de motorisation','ar':'نوع منظومة الدفع'},
      'Land size (m²)': {'sw':'Ukubwa wa kiwanja (m²)','fr':'Superficie du terrain (m²)','ar':'مساحة الأرض (م²)'},
      'Land use': {'sw':'Matumizi ya ardhi','fr':'Usage du terrain','ar':'استخدام الأرض'},
      'Title / document status': {'sw':'Hali ya hati','fr':'Statut du titre / document','ar':'حالة سند الملكية / المستندات'},
      'Zoning / permitted use': {'sw':'Matumizi yanayoruhusiwa','fr':'Zonage / usage autorisé','ar':'التصنيف التنظيمي / الاستخدام المسموح'},
      'Road access': {'sw':'Ufikiaji wa barabara','fr':'Accès routier','ar':'الوصول إلى الطريق'},
      'Road frontage (m)': {'sw':'Upana wa mbele (m)','fr':'Façade sur route (m)','ar':'واجهة الطريق (م)'},
      'Plot frontage (m)': {'sw':'Upana wa mbele wa kiwanja (m)','fr':'Façade du terrain (m)','ar':'واجهة الأرض (م)'},
      'Utilities available': {'sw':'Huduma zilizopo','fr':'Raccordements disponibles','ar':'الخدمات المتاحة'},
      'Colour': {'sw':'Rangi','fr':'Couleur','ar':'اللون'},
      'Additional details': {'sw':'Maelezo ya ziada','fr':'Détails supplémentaires','ar':'تفاصيل إضافية'},
      'Choose a suggestion or type your own': {'sw':'Chagua pendekezo au andika mwenyewe','fr':'Choisissez une suggestion ou saisissez votre texte','ar':'اختر اقتراحاً أو اكتب بنفسك'},
      'Seller-supplied details; not independently verified.': {'sw':'Maelezo yaliyotolewa na muuzaji; hayajathibitishwa kwa kujitegemea.','fr':'Informations fournies par le vendeur, non vérifiées indépendamment.','ar':'بيانات يقدمها البائع ولم يتم التحقق منها بشكل مستقل.'},
    };
    return translations[key]?[language] ?? key;
  }
}
), '');

  static List<String> suggestionsFor(String category, String brand) {
    if (category == 'Vehicles' || category == 'Motorcycles & Scooters' || category == 'Car Parts & Accessories') {
      return vehicleModels[brand] ?? const [];
    }
    const commonModels = <String, List<String>>{
      'Phones & Tablets': ['iPhone 13','iPhone 14','iPhone 15','iPhone 16','Galaxy S22','Galaxy S23','Galaxy S24','Galaxy A15','Galaxy A25','Galaxy A55','Redmi Note 13','Tecno Camon 30','Infinix Note 40'],
      'Phones & tablets': ['iPhone 13','iPhone 14','iPhone 15','iPhone 16','Galaxy S22','Galaxy S23','Galaxy S24','Galaxy A15','Galaxy A25','Galaxy A55','Redmi Note 13','Tecno Camon 30','Infinix Note 40'],
      'Computers & Accessories': ['MacBook Air','MacBook Pro','ThinkPad','Latitude','Pavilion','EliteBook','Inspiron','Vostro','Aspire','IdeaPad'],
      'TVs & Audio': ['4K Smart TV','Android TV','OLED TV','Bluetooth speaker','Soundbar','Home theatre'],
      'Home Appliances': ['Double-door fridge','Chest freezer','Front-load washer','Top-load washer','Inverter AC','Microwave oven'],
    };
    return commonModels[category] ?? const [];
  }

  static String label(String key, String language) {
    const translations = <String, Map<String, String>>{
      'Subcategory': {'sw':'Kategoria ndogo','fr':'Sous-catégorie','ar':'الفئة الفرعية'},
      'Property type': {'sw':'Aina ya mali','fr':'Type de bien','ar':'نوع العقار'},
      'Sale or rent': {'sw':'Uuzaji au upangishaji','fr':'Vente ou location','ar':'بيع أم إيجار'},
      'Bedrooms': {'sw':'Vyumba vya kulala','fr':'Chambres','ar':'غرف النوم'},
      'Bathrooms': {'sw':'Bafu','fr':'Salles de bain','ar':'الحمامات'},
      'Area (m²)': {'sw':'Eneo (m²)','fr':'Surface (m²)','ar':'المساحة (م²)'},
      'Furnished': {'sw':'Ina samani','fr':'Meublé','ar':'مفروش'},
      'Ownership': {'sw':'Umiliki','fr':'Propriété','ar':'الملكية'},
      'Floor': {'sw':'Ghorofa','fr':'Étage','ar':'الطابق'},

      'Brand / make': {'sw':'Chapa / kampuni','fr':'Marque / constructeur','ar':'العلامة التجارية / الشركة المصنعة'},
      'Model': {'sw':'Muundo / modeli','fr':'Modèle','ar':'الموديل'},
      'Year': {'sw':'Mwaka','fr':'Année','ar':'سنة الصنع'},
      'Vehicle type': {'sw':'Aina ya gari','fr':'Type de véhicule','ar':'نوع المركبة'},
      'Transmission': {'sw':'Gia ya kuhamisha nguvu','fr':'Transmission','ar':'ناقل الحركة'},
      'Fuel type': {'sw':'Aina ya mafuta','fr':'Carburant','ar':'نوع الوقود'},
      'Condition': {'sw':'Hali','fr':'État','ar':'الحالة'},
      'Body type': {'sw':'Aina ya mwili','fr':'Carrosserie','ar':'نوع الهيكل'},
      'Mileage (km)': {'sw':'Umbali (km)','fr':'Kilométrage (km)','ar':'المسافة المقطوعة (كم)'},
      'Engine capacity (cc)': {'sw':'Ujazo wa injini (cc)','fr':'Cylindrée (cc)','ar':'سعة المحرك (cc)'},
      'Drivetrain': {'sw':'Mfumo wa kuendesha','fr':'Transmission intégrale','ar':'نظام الدفع'},
      'Registered in Tanzania': {'sw':'Imesajiliwa Tanzania','fr':'Immatriculé en Tanzanie','ar':'مسجلة في تنزانيا'},
      'Facilities & amenities': {'sw':'Vifaa na huduma','fr':'Équipements et services','ar':'المرافق والخدمات'},
      'Powertrain type': {'sw':'Aina ya mfumo wa nguvu','fr':'Type de motorisation','ar':'نوع منظومة الدفع'},
      'Land size (m²)': {'sw':'Ukubwa wa kiwanja (m²)','fr':'Superficie du terrain (m²)','ar':'مساحة الأرض (م²)'},
      'Land use': {'sw':'Matumizi ya ardhi','fr':'Usage du terrain','ar':'استخدام الأرض'},
      'Title / document status': {'sw':'Hali ya hati','fr':'Statut du titre / document','ar':'حالة سند الملكية / المستندات'},
      'Zoning / permitted use': {'sw':'Matumizi yanayoruhusiwa','fr':'Zonage / usage autorisé','ar':'التصنيف التنظيمي / الاستخدام المسموح'},
      'Road access': {'sw':'Ufikiaji wa barabara','fr':'Accès routier','ar':'الوصول إلى الطريق'},
      'Road frontage (m)': {'sw':'Upana wa mbele (m)','fr':'Façade sur route (m)','ar':'واجهة الطريق (م)'},
      'Plot frontage (m)': {'sw':'Upana wa mbele wa kiwanja (m)','fr':'Façade du terrain (m)','ar':'واجهة الأرض (م)'},
      'Utilities available': {'sw':'Huduma zilizopo','fr':'Raccordements disponibles','ar':'الخدمات المتاحة'},
      'Colour': {'sw':'Rangi','fr':'Couleur','ar':'اللون'},
      'Additional details': {'sw':'Maelezo ya ziada','fr':'Détails supplémentaires','ar':'تفاصيل إضافية'},
      'Choose a suggestion or type your own': {'sw':'Chagua pendekezo au andika mwenyewe','fr':'Choisissez une suggestion ou saisissez votre texte','ar':'اختر اقتراحاً أو اكتب بنفسك'},
      'Seller-supplied details; not independently verified.': {'sw':'Maelezo yaliyotolewa na muuzaji; hayajathibitishwa kwa kujitegemea.','fr':'Informations fournies par le vendeur, non vérifiées indépendamment.','ar':'بيانات يقدمها البائع ولم يتم التحقق منها بشكل مستقل.'},
    };
    return translations[key]?[language] ?? key;
  }
}
