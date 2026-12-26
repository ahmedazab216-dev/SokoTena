/// Curated, editable category suggestions for the Tanzania marketplace.
/// Suggestions are deliberately local and deterministic; sellers can still type
/// a make/model that is not in the catalogue. AI drafts remain advisory only.
class MarketplaceCategoryTaxonomy {
  static const List<String> topLevelCategories = [
    'Vehicles', 'Property', 'Phones & tablets', 'Computers & networking',
    'Electronics', 'Home appliances', 'Kitchen appliances', 'Furniture',
    'Home, kitchen & garden', 'Fashion & clothing', 'Shoes, bags & accessories',
    'Health & beauty', 'Baby & children', 'Sports & outdoors',
    'Tools & building materials', 'Business & industrial equipment',
    'Agriculture & farming', 'Pets & pet supplies', 'Books & stationery',
    'Services', 'Jobs', 'Seeking Work & CVs', 'Leisure & Activities', 'Other',
  ];

  // Canonical keys used by marketplace_category_attributes and products.attributes.
  static const String vehicleMakeAttributeKey = 'make';
  static const String vehicleFuelAttributeKey = 'fuel';

  static String brandAttributeKeyFor(String category) =>
      category == 'Vehicles' || category == 'Motorcycles & Scooters'
          ? vehicleMakeAttributeKey
          : 'brand';

  static const Map<String, List<String>> subcategories = {
    'Vehicles': ['Cars','Luxury cars','SUVs','Sedans','Hatchbacks','Pickup trucks','Vans, buses & trucks','Buses & microbuses','Motorcycles','Motorcycles & scooters','Three-wheelers','Construction & heavy machinery','Vehicle parts & accessories','Tyres & wheels','Vehicle services','Trucks & trailers','Sports cars','Classic cars','Electric vehicles'],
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
    'Home Appliances': ['Fans','Standing fans','Ceiling fans','Wall fans','Table fans','Tower fans','Portable fans','Rechargeable fans','Washing machines','Refrigerators','Freezers','Air conditioners','Air coolers','Irons','Steam irons','Vacuum cleaners','Garment steamers','Air purifiers','Water heaters','Sewing machines','Room heaters','Humidifiers','Dehumidifiers','Small appliances'],
    'Home appliances': ['Fans','Standing fans','Ceiling fans','Wall fans','Table fans','Tower fans','Portable fans','Rechargeable fans','Washing machines','Refrigerators','Freezers','Air conditioners','Air coolers','Irons','Steam irons','Vacuum cleaners','Garment steamers','Air purifiers','Water heaters','Sewing machines','Room heaters','Humidifiers','Dehumidifiers','Small appliances'],
    'Kitchen Appliances': ['Refrigerators','Cookers & ovens','Chest and deep freezers','Ovens','Blenders','Water dispensers','Microwaves','Kettles','Food grinders','Mixers','Air fryers','Stoves','Juicers','Rice cookers','Coffee machines','Food processors','Deep fryers','Dishwashers','Toasters','Grills & outdoor cooking','Ice makers','Sandwich makers','Meat grinders','Popcorn makers','Breakfast maker machines'],
    'Kitchen appliances': ['Refrigerators','Cookers & ovens','Chest and deep freezers','Ovens','Blenders','Water dispensers','Microwaves','Kettles','Food grinders','Mixers','Air fryers','Stoves','Juicers','Rice cookers','Coffee machines','Food processors','Deep fryers','Dishwashers','Toasters','Grills & outdoor cooking','Ice makers','Sandwich makers','Meat grinders','Popcorn makers','Breakfast maker machines'],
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
    'Electronics': ['Laptops & Computers','TV & Video Equipment','Audio & Music Equipment','Headphones','Photo & Video Cameras','Security & Surveillance','Networking Products','Printers & Scanners','Computer Monitors','Computer Hardware','Computer Accessories','Video Games & Consoles'],
    'Home, Furniture & Appliances': ['Furniture','Lighting','Storage & Organization','Home Accessories','Home Appliances','Kitchen Appliances','Kitchenware & Cookware','Garden Supplies'],
    'Commercial Equipment & Tools': ['Medical Equipment & Supplies','Manufacturing Equipment','Retail & Store Equipment','Restaurant & Catering Equipment','Stationery & Office Equipment','Safety Equipment & Protective Gear','Manufacturing Materials & Supplies','Salon & Beauty Equipment','Printing & Graphics Equipment','Stage & Event Equipment'],
    'Restaurant & Catering Equipment': ['Commercial Kitchen Equipment','Catering Supplies'],
    'Commercial Kitchen Equipment': ['Commercial Ovens','Commercial Bakery Ovens','Industrial Mixers','Commercial Deep Fryers','Popcorn Machines','Commercial Refrigerators & Freezers','Commercial Food Preparation Equipment','Beverage & Coffee Equipment','Food Display & Warming Equipment'],
    'Retail & Store Equipment': ['Display Showcases','Retail Displays','Commercial Scales','Money Counting Machines','Store Shelving','POS Equipment'],
    'Manufacturing Equipment': ['Industrial Machines','Water Treatment Machines','Packaging Machines','Workshop Equipment'],
    'Repair & Construction': ['Electrical Equipment','Generators','Solar & Renewable Energy','Welding Machinery','Compressors','Inverters & Backup Batteries','Plumbing & Water Systems','Electrical Hand Tools','Hand Tools','Measuring & Testing Tools','Doors & Security','Building Materials'],
    'Services': ['Building & Trades Services','Printing Services','Agriculture & Farm Services','Design & Digital Marketing','Auto Services','Computer & IT Services','Repair Services','Cleaning Services','Manufacturing Services','Logistics Services','Legal Services','Accounting & Tax Services','Recruitment Services','Rental Services','Travel & Tours','Classes & Courses','Child Care & Education','Photography & Video','Catering & Event Services','Landscaping & Gardening','Pet Services'],
    'Leisure & Activities': ['Sports Equipment','Gym Equipment','Musical Instruments & Gear','Books & Table Games','Outdoor & Camping Gear','Personal Mobility','Arts & Crafts'],
    'Food, Agriculture & Farming': ['Farm Machinery','Irrigation & Water Systems','Livestock & Poultry','Seeds & Fertilizers','Animal Feed','Farm Tools & Supplies','Food & Produce'],
    'Business & Industrial Equipment': ['Office equipment','Commercial machines','Refrigeration','Generators','Restaurant & Catering Equipment','Retail & Store Equipment','Manufacturing Equipment','Medical Equipment','Safety Equipment'],
    'Agriculture & Farming': ['Farm machinery','Irrigation','Livestock equipment','Seeds & supplies'],
    'Pets & Pet Supplies': ['Pets','Pet food','Pet accessories','Animal housing'],
    'Health & Beauty': ['Beauty devices','Hair care','Skincare','Personal care'],
    'Collectibles & Antiques': ['Art','Coins','Antiques','Collectibles'],
    'Jobs': ['Full-time jobs','Part-time jobs','Contract jobs','Temporary jobs','Internships','Remote jobs','Hospitality & tourism','Sales & marketing','Drivers & transport','Construction & engineering','IT & software','Administration & office','Finance & accounting','Healthcare','Education','Manufacturing','Security','Domestic work'],
    'Seeking Work & CVs': ['CVs & resumes','Drivers seeking work','Sales & marketing','IT & technology','Administration & office','Hospitality & catering','Skilled trades','Healthcare','Education','Domestic services'],
    'Leisure & Activities': ['Sports equipment','Gym & fitness','Camping & hiking','Musical instruments','Books & board games','Arts & crafts','Collectibles & antiques','Events & entertainment','Personal mobility'],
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
    'Home Appliances': ['Ailyons','Arctic','Ariston','Bajaj','Beko','Binatone','Black & Decker','Bosch','Bruhm','Dolphin','Hisense','LG','Midea','Panasonic','Philips','Ramtons','Samsung','Sharp','TCL','Von','Whirlpool','Westpoint','Nasco','Sayona','VON Hotpoint'],
    'Home appliances': ['Ailyons','Arctic','Ariston','Bajaj','Beko','Binatone','Black & Decker','Bosch','Bruhm','Dolphin','Hisense','LG','Midea','Panasonic','Philips','Ramtons','Samsung','Sharp','TCL','Von','Whirlpool','Westpoint','Nasco','Sayona','VON Hotpoint'],
    'Kitchen Appliances': ['Beko','Bosch','Braun','Bruhm','Decakila','Hisense','Kenwood','LG','Midea','Panasonic','Philips','Raf','Ramtons','Samsung','Sharp','Silver Crest','Sokany','TCL','Von','Westpoint','Nasco','Sayona','Ailyons','Moulinex','Black & Decker'],
    'Kitchen appliances': ['Beko','Bosch','Braun','Bruhm','Decakila','Hisense','Kenwood','LG','Midea','Panasonic','Philips','Raf','Ramtons','Samsung','Sharp','Silver Crest','Sokany','TCL','Von','Westpoint','Nasco','Sayona','Ailyons','Moulinex','Black & Decker'],
    'Vehicles': vehicleMakes,
    'Real Estate': [],
    'Property': [],
    'Motorcycles & Scooters': vehicleMakes,
    'Car Parts & Accessories': vehicleMakes,
    'Bicycles': ['Giant','Trek','Specialized','Cannondale','Scott','Phoenix','Other'],
  };

  /// Normalizes both database slugs and seller-entered labels to the same key.
  static String slugFor(String value) {
    final normalized = value.trim().toLowerCase();
    const jijiSlugs = <String, String>{
      'vans, buses & trucks': 'vans-buses-trucks',
      'buses & microbuses': 'buses-microbuses',
      'motorcycles & scooters': 'motorcycles',
      'trucks & trailers': 'trucks-trailers',
      'construction & heavy machinery': 'heavy-machinery',
      'vehicle parts & accessories': 'vehicle-parts',
      'tyres & wheels': 'tyres-wheels',
      'land & plots for sale': 'land-for-sale',
      'land & plots for rent': 'land-for-rent',
      'commercial property for sale': 'commercial-for-sale',
      'commercial property for rent': 'commercial-for-rent',
      'rooms & studios': 'rooms',
      'short stays & holiday rentals': 'short-stays',
    };
    return jijiSlugs[normalized] ?? normalized
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  /// Category-aware brand choices. Database labels can differ in capitalization.
  static List<String> brandsFor(String category) {
    final key = brands.keys.firstWhere(
      (candidate) => candidate.toLowerCase() == category.trim().toLowerCase(),
      orElse: () => '',
    );
    return key.isEmpty ? const <String>[] : brands[key]!;
  }

  /// Deterministic product-name routing; works offline and does not consume AI credits.
  /// Returns the root category and first subcategory slugs.
  static List<String>? suggestedCategoryPathForTitle(String title) {
    final value = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');
    bool hasAny(List<String> words) => words.any((word) =>
        RegExp(r'\b' + RegExp.escape(word) + r'\b').hasMatch(value));
    if (hasAny(['van','minivan','minibus'])) return const ['vehicles','vans-buses-trucks'];
    if (hasAny(['fan','fans','ceiling fan','standing fan','table fan','tower fan','wall fan'])) {
      return const ['home-appliances','fans'];
    }
    if (hasAny(['blender','blenders','smoothie blender'])) return const ['kitchen-appliances','blenders'];
    if (hasAny(['popcorn maker','popcorn machine'])) return const ['kitchen-appliances','popcorn-makers'];
    if (hasAny(['washing machine','washer'])) return const ['home-appliances','washing-machines'];
    if (hasAny(['vacuum cleaner','vacuum'])) return const ['home-appliances','vacuum-cleaners'];
    if (hasAny(['iron','steam iron'])) return const ['home-appliances','irons'];
    if (hasAny(['microwave'])) return const ['kitchen-appliances','microwaves'];
    if (hasAny(['kettle'])) return const ['kitchen-appliances','kettles'];
    if (hasAny(['refrigerator','fridge'])) return const ['kitchen-appliances','refrigerators'];
    return null;
  }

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
