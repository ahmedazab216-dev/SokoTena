import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
bool supabaseReady = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
    supabaseReady = true;
  }
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.white,
  ));
  runApp(const SokoLinkApp());
}

const ink = Color(0xFF102544);
const green = Color(0xFF1769E0); // SokoLink primary cobalt blue
const flagBlue = Color(0xFF0EA5E9); // bright blue accent
const flagYellow = Color(0xFFF2C66D); // restrained champagne accent
const gold = Color(0xFFD6AD62);
const cream = Color(0xFFF4F7FC);

class TanzaniaFlagBackgroundPainter extends CustomPainter {
  final int style;
  const TanzaniaFlagBackgroundPainter(this.style);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final colors = switch (style) {
      0 => const [Color(0xFFEAF2FF), Color(0xFFF7FAFF), Color(0xFFE8F4FF)],
      1 => const [Color(0xFFE9F8F1), Color(0xFFEAF3FF), Color(0xFFF7FBFF)],
      _ => const [Color(0xFFF5F8FF), Color(0xFFE5F0FF), Color(0xFFFDFEFF)],
    };
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );

    if (style == 0) {
      // A subtle Tanzania-inspired diagonal ribbon, with blue kept dominant.
      final ribbon = Path()
        ..moveTo(size.width * .72, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height * .17)
        ..lineTo(size.width * .80, size.height * .25)
        ..close();
      canvas.drawPath(ribbon, Paint()..color = const Color(0xFF1769E0).withOpacity(.10));
      final goldRibbon = Path()
        ..moveTo(size.width * .78, 0)
        ..lineTo(size.width * .84, 0)
        ..lineTo(size.width * .91, size.height * .20)
        ..lineTo(size.width * .86, size.height * .22)
        ..close();
      canvas.drawPath(goldRibbon, Paint()..color = const Color(0xFFF2C66D).withOpacity(.22));
    } else if (style == 1) {
      canvas.drawCircle(
        Offset(size.width * .96, size.height * .10),
        size.width * .43,
        Paint()..color = const Color(0xFF16A36A).withOpacity(.09),
      );
      canvas.drawCircle(
        Offset(size.width * .04, size.height * .86),
        size.width * .40,
        Paint()..color = const Color(0xFF1769E0).withOpacity(.09),
      );
    } else {
      canvas.drawCircle(
        Offset(size.width * .98, size.height * .08),
        size.width * .46,
        Paint()..color = const Color(0xFF1769E0).withOpacity(.08),
      );
      canvas.drawCircle(
        Offset(size.width * .02, size.height * .90),
        size.width * .38,
        Paint()..color = const Color(0xFF0EA5E9).withOpacity(.07),
      );
      canvas.drawCircle(
        Offset(size.width * .78, size.height * .58),
        size.width * .16,
        Paint()..color = Colors.white.withOpacity(.38),
      );
    }
  }

  @override
  bool shouldRepaint(covariant TanzaniaFlagBackgroundPainter oldDelegate) =>
      oldDelegate.style != style;
}
class SokoLinkApp extends StatelessWidget {
  const SokoLinkApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SokoLink',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: Brightness.light).copyWith(
        primary: green,
        secondary: flagBlue,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 2,
        shadowColor: Color(0x14102544),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide(color: Color(0xFFE4EAF3))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide(color: green, width: 1.5)),
      ),
    ),
    home: const HomePage(),
  );
}

class ProductVideoPlayer extends StatefulWidget {
  final String url;
  const ProductVideoPlayer({super.key,required this.url});
  @override State<ProductVideoPlayer> createState()=>_ProductVideoPlayerState();
}
class _ProductVideoPlayerState extends State<ProductVideoPlayer> {
  late final VideoPlayerController controller;
  @override void initState(){super.initState();controller=VideoPlayerController.networkUrl(Uri.parse(widget.url))..initialize().then((_){if(mounted)setState((){});});}
  @override void dispose(){controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Seller video',style:TextStyle(fontWeight:FontWeight.bold,color:ink)),const SizedBox(height:8),
    if(!controller.value.isInitialized) const SizedBox(height:160,child:Center(child:CircularProgressIndicator()))
    else AspectRatio(aspectRatio:controller.value.aspectRatio,child:Stack(alignment:Alignment.center,children:[VideoPlayer(controller),IconButton(onPressed:(){setState(()=>controller.value.isPlaying?controller.pause():controller.play());},icon:Icon(controller.value.isPlaying?Icons.pause_circle:Icons.play_circle,color:Colors.white,size:58))]))
  ]);
}

class Product {
  final String id, name, category, emoji, price, location, description;
  final String? imagePath, imageUrl, videoUrl, condition;
  final List<String> imagePaths, imageUrls;
  const Product(this.id, this.name, this.category, this.emoji, this.price, this.location, this.description, {this.imagePath,this.imageUrl,this.videoUrl,this.condition,this.imagePaths=const [],this.imageUrls=const []});
  Map<String,dynamic> toJson() => {'id':id,'name':name,'category':category,'emoji':emoji,'price':price,'location':location,'description':description,'imagePath':imagePath,'imageUrl':imageUrl,'videoUrl':videoUrl,'condition':condition,'imagePaths':imagePaths,'imageUrls':imageUrls};
  factory Product.fromJson(Map<String,dynamic> j) => Product(j['id'],j['name'],j['category'],j['emoji'],j['price'],j['location'],j['description'],imagePath:j['imagePath'],imageUrl:j['imageUrl'],videoUrl:j['videoUrl'],condition:j['condition'],imagePaths:List<String>.from(j['imagePaths'] ?? (j['imagePath']==null?[]:[j['imagePath']])),imageUrls:List<String>.from(j['imageUrls'] ?? (j['imageUrl']==null?[]:[j['imageUrl']])));
}

const products = [
  Product('p1','Fresh Tomatoes','Groceries','🍅','2,500','Kariakoo','Fresh local tomatoes, sold by the selected market vendor.'),
  Product('p2','Organic Bananas','Groceries','🍌','3,000','Mbezi','Fresh bananas sourced from local sellers.'),
  Product('p3','Wireless Earbuds','Electronics','🎧','25,000','Posta','Wireless earbuds for everyday listening.'),
  Product('p4','Everyday Backpack','Fashion','🎒','18,000','Mwenge','A practical backpack for work, school and travel.'),
  Product('p5','Kitchen Blender','Home','🥤','45,000','Sinza','A useful blender for everyday kitchen needs.'),
  Product('p6','Fresh Avocados','Groceries','🥑','1,500','Kinyerezi','Fresh avocados from a local seller.'),
];

class LocalOrder {
  final String number, customer, phone, address, items, total;
  final List<String> imagePaths;
  final bool online;
  LocalOrder(this.number,this.customer,this.phone,this.address,this.items,this.total,this.imagePaths,{this.online=false});
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0, category = 0, backgroundStyle = 0;
  String appLanguage = 'en';
  String countryCode = 'TZ';
  String search = '';
  final Map<String,int> cart = {};
  final Set<String> saved = {};
  final List<LocalOrder> orders = [];
  List<Product> myProducts = [...products];
  bool productsLoaded = false;
  int productsOffset = 0;
  bool hasMoreProducts = true;
  bool loadingMoreProducts = false;

  @override
  void initState() { super.initState(); _initializeApp(); }

  Future<void> _initializeApp() async {
    await _loadPreferences();
    await _loadProducts();
  }

  Future<void> _loadPreferences() async {
    final prefs=await SharedPreferences.getInstance();
    if(!mounted)return;
    setState(() { backgroundStyle=prefs.getInt('sokotena_background_style')??0; appLanguage=prefs.getString('sokotena_language')??'en'; countryCode='TZ'; });
  }
  Future<void> _setBackground(int value) async {
    setState(()=>backgroundStyle=value);
    final prefs=await SharedPreferences.getInstance();
    await prefs.setInt('sokotena_background_style',value);
  }
  String get currencyCode => countryCode=='KE' ? 'KES' : 'TZS';
  String get countryName => countryCode=='KE' ? 'Kenya 🇰🇪' : 'Tanzania 🇹🇿';
  String get defaultCity => countryCode=='KE' ? 'Nairobi' : 'Dar es Salaam';

  Future<void> _setLanguage(String value) async {
    setState(()=>appLanguage=value);
    final prefs=await SharedPreferences.getInstance();
    await prefs.setString('sokotena_language',value);
  }
  String tr(String key) {
    const words={
      'Shop':{'ar':'السوق','sw':'Soko','fr':'Boutique'},'Saved':{'ar':'المحفوظات','sw':'Zilizohifadhiwa','fr':'Enregistrés'},'Cart':{'ar':'السلة','sw':'Kikapu','fr':'Panier'},'Orders':{'ar':'الطلبات','sw':'Maagizo','fr':'Commandes'},'Account':{'ar':'حسابي','sw':'Akaunti','fr':'Compte'},
      'Search products...':{'ar':'ابحث عن المنتجات...','sw':'Tafuta bidhaa...','fr':'Rechercher des produits...'},'WELCOME TO SOKOLINK':{'ar':'أهلاً بك في سوكو لينك','sw':'KARIBU SOKOLINK','fr':'BIENVENUE CHEZ SOKOLINK'},'Your market. Your choice.':{'ar':'سوقك.. اختيارك','sw':'Soko lako. Chaguo lako.','fr':'Votre marché. Votre choix.'},
      'Welcome to SokoLink':{'ar':'أهلاً بك في سوكو لينك','sw':'Karibu SokoLink','fr':'Bienvenue sur SokoLink'},'Test server connection':{'ar':'اختبار الاتصال بالخادم','sw':'Jaribu muunganisho','fr':'Tester la connexion'},'Sign in with email':{'ar':'الدخول بالبريد الإلكتروني','sw':'Ingia kwa barua pepe','fr':'Se connecter par e-mail'},'Sign out':{'ar':'تسجيل الخروج','sw':'Toka','fr':'Se déconnecter'},'Add a product':{'ar':'أضف منتجاً','sw':'Ongeza bidhaa','fr':'Ajouter un produit'},'Choose your background':{'ar':'اختر خلفية التطبيق','sw':'Chagua mandhari','fr':'Choisir l’arrière-plan'},'Language':{'ar':'اللغة','sw':'Lugha','fr':'Langue'},'Classic Tanzania':{'ar':'ألوان تنزانيا الكلاسيكية','sw':'Rangi za Tanzania','fr':'Tanzanie classique'},'Green & Blue':{'ar':'الأخضر والأزرق','sw':'Kijani na bluu','fr':'Vert et bleu'},'Soft Gradient':{'ar':'تدرج هادئ','sw':'Mchanganyiko laini','fr':'Dégradé doux'}
    };
    return words[key]?[appLanguage]??key;
  }

  Future<void> _loadProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('sokotena_my_products');
    if (raw != null) {
      final decoded = jsonDecode(raw) as List;
      if (mounted) setState(() { myProducts = decoded.map((e)=>Product.fromJson(Map<String,dynamic>.from(e))).toList(); productsLoaded = true; });
    } else if (mounted) { setState(()=>productsLoaded=true); }
    await _loadOnlineProducts();
    await _loadOnlineOrders();
  }

  Future<void> _loadOnlineProducts({bool loadMore = false}) async {
    if (!supabaseReady || (loadMore && (loadingMoreProducts || !hasMoreProducts))) return;
    if (loadMore && mounted) setState(() => loadingMoreProducts = true);
    try {
      const pageSize = 40;
      final start = loadMore ? productsOffset : 0;
      final rows = await Supabase.instance.client
          .from('products')
          .select('id,name,category,emoji,price_amount,price_currency,country_code,location,description,image_url,image_urls,video_url,condition')
          .eq('is_active', true)
          .eq('country_code', countryCode)
          .order('created_at', ascending: false)
          .range(start, start + pageSize - 1);
      final online = rows.map<Product>((row) => Product(
        row['id'].toString(), row['name'] ?? '', row['category'] ?? 'Other', row['emoji'] ?? '🛍️',
        (row['price_amount'] ?? 0).toString(), row['location'] ?? '', row['description'] ?? '',
        imageUrl: row['image_url'] as String?,
        imageUrls: List<String>.from(row['image_urls'] ?? (row['image_url']==null?[]:[row['image_url']])),
        videoUrl: row['video_url'] as String?, condition: row['condition'] as String?,
      )).toList();
      if (mounted) setState(() {
        myProducts = loadMore ? [...myProducts, ...online] : online;
        productsOffset = start + online.length;
        hasMoreProducts = online.length == pageSize;
        loadingMoreProducts = false;
      });
    } catch (e) {
      // Backward-compatible Tanzania read while the country/currency migration
      // is awaiting deployment. Kenya requires the new schema and never falls
      // back to TZS products.
      if (countryCode == 'TZ') {
        try {
          const pageSize = 40;
          final start = loadMore ? productsOffset : 0;
          final legacyRows = await Supabase.instance.client
              .from('products')
              .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
              .eq('is_active', true)
              .order('created_at', ascending: false)
              .range(start, start + pageSize - 1);
          final legacyProducts = legacyRows.map<Product>((row) => Product(
            row['id'].toString(), row['name'] ?? '', row['category'] ?? 'Other',
            row['emoji'] ?? '🛍️', (row['price_tzs'] ?? 0).toString(),
            row['location'] ?? '', row['description'] ?? '',
            imageUrl: row['image_url'] as String?,
            imageUrls: List<String>.from(row['image_urls'] ?? (row['image_url']==null?[]:[row['image_url']])),
            videoUrl: row['video_url'] as String?, condition: row['condition'] as String?,
          )).toList();
          if (mounted) setState(() {
            myProducts = loadMore ? [...myProducts, ...legacyProducts] : legacyProducts;
            productsOffset = start + legacyProducts.length;
            hasMoreProducts = legacyProducts.length == pageSize;
            loadingMoreProducts = false;
          });
          return;
        } catch (legacyError) {
          debugPrint('SokoLink legacy Tanzania products: $legacyError');
        }
      }
      if (mounted) setState(() => loadingMoreProducts = false);
      debugPrint('SokoLink online products: $e');
    }
  }

  Future<void> _loadOnlineOrders() async {
    if (!supabaseReady || Supabase.instance.client.auth.currentUser == null) return;
    try {
      final rows = await Supabase.instance.client.from('orders').select('id,order_number,customer_name,customer_phone,delivery_address,total_tzs,status,created_at,order_items(product_name,quantity,line_total_tzs)').order('created_at',ascending:false);
      final loaded = rows.map<LocalOrder>((row) {
        final items = (row['order_items'] as List? ?? []).map((item) => (item['product_name'] ?? 'Item').toString() + ' x' + (item['quantity'] ?? 1).toString()).join(', ');
        return LocalOrder(row['order_number']?.toString() ?? row['id'].toString(),row['customer_name']?.toString() ?? '',row['customer_phone']?.toString() ?? '',row['delivery_address']?.toString() ?? '',items,(row['total_tzs'] ?? 0).toString(),const [],online:true);
      }).toList();
      if (mounted) setState(() { orders..clear()..addAll(loaded); });
    } catch (e) {
      debugPrint('SokoLink online orders: $e');
    }
  }
  Future<void> _saveProducts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sokotena_my_products', jsonEncode(myProducts.map((p)=>p.toJson()).toList()));
  }
  final cats = [
    'All',
    'Phones & Tablets',
    'Computers & Accessories',
    'TVs & Audio',
    'Cameras & Photography',
    'Video Games & Consoles',
    'Home Appliances',
    'Furniture',
    'Home & Garden',
    'Kitchen & Dining',
    'Clothing',
    'Shoes',
    'Bags & Accessories',
    'Watches & Jewellery',
    'Baby & Kids',
    'Toys & Games',
    'Sports & Outdoors',
    'Vehicles',
    'Motorcycles & Scooters',
    'Car Parts & Accessories',
    'Bicycles',
    'Tools & Equipment',
    'Building Materials',
    'Books & Stationery',
    'Musical Instruments',
    'Business & Industrial Equipment',
    'Agriculture & Farming',
    'Pets & Pet Supplies',
    'Health & Beauty',
    'Collectibles & Antiques',
    'Other',
  ];
  final Map<String, List<String>> regionDistricts = {
    "Dodoma": ["Kondoa", "Mpwapwa", "Kongwa", "Chamwino", "Dodoma Urban", "Bahi", "Chemba"],
    "Arusha": ["Monduli", "Meru", "Arusha Urban", "Karatu", "Ngorongoro", "Arusha", "Longido"],
    "Kilimanjaro": ["Rombo", "Mwanga", "Same", "Moshi", "Hai", "Moshi Urban", "Siha"],
    "Tanga": ["Lushoto", "Korogwe", "Muheza", "Tanga Urban", "Pangani", "Handeni", "Kilindi", "Mkinga", "Korogwe Township Authority", "Handeni Mji"],
    "Morogoro": ["Kilosa", "Morogoro", "Kilombero", "Ulanga", "Morogoro Urban", "Mvomero", "Gairo"],
    "Pwani": ["Bagamoyo", "Kibaha", "Kisarawe", "Mkuranga", "Rufiji", "Mafia", "Kibaha Urban"],
    "Dar es Salaam": ["Kinondoni", "Ilala", "Temeke"],
    "Lindi": ["Kilwa", "Lindi", "Nachingwea", "Liwale", "Ruangwa", "Lindi Urban"],
    "Mtwara": ["Mtwara", "Newala", "Masasi", "Tandahimba", "Mtwara Urban", "Nanyumbu", "Masasi  Township Authority"],
    "Ruvuma": ["Tunduru", "Songea", "Mbinga", "Songea Urban", "Namtumbo", "Nyasa"],
    "Iringa": ["Iringa", "Mufindi", "Iringa Urban", "Kilolo", "Mafinga Township Authority"],
    "Mbeya": ["Chunya", "Mbeya", "Kyela", "Rungwe", "Mbarali", "Mbeya Urban"],
    "Songwe": ["Songwe", "Ileje", "Mbozi", "Momba", "Tunduma"],
    "Singida": ["Iramba", "Singida", "Manyoni", "Singida Urban", "Ikungi", "Mkalama"],
    "Tabora": ["Nzega", "Igunga", "Uyui", "Urambo", "Sikonge", "Tabora Urban", "Kaliua"],
    "Rukwa": ["Kalambo", "Sumbawanga", "Nkasi", "Sumbawanga Urban"],
    "Kigoma": ["Kibondo", "Kasulu", "Kigoma", "Kigoma  Urban", "Uvinza", "Buhigwe", "Kakonko", "Kasulu Township Authority"],
    "Shinyanga": ["Shinyanga Urban", "Kishapu", "Shinyanga", "Kahama", "Kahama Township Authority"],
    "Kagera": ["Karagwe", "Bukoba", "Muleba", "Biharamulo", "Ngara", "Bukoba Urban", "Missenyi", "Kyerwa"],
    "Mwanza": ["Ukerewe", "Magu", "Nyamagana", "Kwimba", "Sengerema", "Ilemela", "Misungwi"],
    "Mara": ["Tarime", "Serengeti", "Musoma", "Bunda", "Rorya", "Butiam", "Musoma Urban"],
    "Manyara": ["Babati", "Hanang", "Mbulu", "Simanjiro", "Kiteto", "Babati Urban"],
    "Njombe": ["Njombe Urban", "Wanging'ombe", "Makete", "Njombe", "Ludewa", "Makambako Township Authority"],
    "Katavi": ["Mpanda Urban", "Mpanda", "Mlele"],
    "Simiyu": ["Bariadi", "Itilima", "Meatu", "Maswa", "Busega"],
    "Geita": ["Geita", "Nyang'hwale", "Mbogwe", "Bukombe", "Chato"],
    "Kaskazini Unguja": ["Kaskazini A", "Kaskazini B"],
    "Kusini Unguja": ["Kati", "Kusini"],
    "Mjini Magharibi": ["Magharibi", "Mjini"],
    "Kaskazini Pemba": ["Wete", "Micheweni"],
    "Kusini Pemba": ["Chake Chake", "Mkoani"]
  };
  late final List<String> regions = regionDistricts.keys.toList();

  Future<String> _persistPickedImage(XFile image) async {
    final directory=await getApplicationDocumentsDirectory();
    final extension=image.path.contains('.') ? image.path.split('.').last : 'jpg';
    final filename='sokotena_\u0024{DateTime.now().microsecondsSinceEpoch}.$extension';
    return (await File(image.path).copy('\u0024{directory.path}/$filename')).path;
  }

  int get cartCount => cart.values.fold(0,(a,b)=>a+b);
  List<Product> get shown => myProducts.where((p) =>
    (category == 0 || p.category == cats[category]) &&
    p.name.toLowerCase().contains(search.toLowerCase())).toList();
  int priceOf(Product p) => int.parse(p.price.replaceAll(',',''));
  int get total => myProducts.fold(0,(sum,p)=>sum+priceOf(p)*(cart[p.id]??0));
  String money(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',');

  void add(Product p) => setState(()=>cart[p.id]=(cart[p.id]??0)+1);
  void changeQty(Product p,int delta) => setState(() {
    final next=(cart[p.id]??0)+delta;
    if(next<=0) { cart.remove(p.id); } else { cart[p.id]=next; }
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(children:[
      Positioned.fill(child: CustomPaint(painter: TanzaniaFlagBackgroundPainter(backgroundStyle))),
      SafeArea(child: tab==0 ? _shop() : tab==1 ? _saved() : tab==2 ? _cart() : tab==3 ? _orders() : _account()),
    ]),
    bottomNavigationBar: SafeArea(top:false,bottom:true,child:NavigationBar(selectedIndex:tab,backgroundColor:Colors.white,
      onDestinationSelected:(i)=>setState(()=>tab=i),
      destinations:[
        NavigationDestination(icon:const Icon(Icons.storefront_outlined),selectedIcon:const Icon(Icons.storefront),label:tr('Shop')),
        NavigationDestination(icon:const Icon(Icons.favorite_border),selectedIcon:const Icon(Icons.favorite),label:tr('Saved')),
        NavigationDestination(icon:Badge(label:Text('$cartCount'),isLabelVisible:cartCount>0,child:const Icon(Icons.shopping_bag_outlined)),label:tr('Cart')),
        NavigationDestination(icon:const Icon(Icons.receipt_long_outlined),label:tr('Orders')),
        NavigationDestination(icon:const Icon(Icons.person_outline),label:tr('Account')),
      ])),
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
    child: Row(children: [
      Container(
        width: 64, height: 52,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE6EDE8)),
          boxShadow: [BoxShadow(color: ink.withOpacity(.10), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        clipBehavior: Clip.antiAlias,
        child: const Center(
          child: Icon(Icons.handshake_rounded, color: green, size: 36),
        ),
      ),
      const SizedBox(width: 11),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('SokoLink', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: ink)),
        Text(tr('Your market. Your choice.'), style: const TextStyle(fontSize: 11, color: Colors.black54)),
      ])),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFD8E2EF))),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Text('🇹🇿', style: TextStyle(fontSize: 17)),
          SizedBox(width: 6),
          Text('Tanzania', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: green)),
        ]),
      ),
    ]),
  );

  Widget _shop() => CustomScrollView(slivers:[
    SliverToBoxAdapter(child:_header()),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,4,20,16),child:TextField(onChanged:(v)=>setState(()=>search=v),
      decoration:InputDecoration(hintText:tr('Search products...'),prefixIcon:const Icon(Icons.search,color:green),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none))))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Container(padding:const EdgeInsets.all(20),
      decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF123B78),Color(0xFF1769E0),Color(0xFF0EA5E9)]),borderRadius:BorderRadius.circular(22),border:Border.all(color:gold.withOpacity(.75),width:1.2),boxShadow:[BoxShadow(color:ink.withOpacity(.12),blurRadius:14,offset:const Offset(0,6))]),
      child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(tr('WELCOME TO SOKOLINK'),style:const TextStyle(color:Colors.white70,fontSize:9,fontWeight:FontWeight.bold,letterSpacing:1)), 
        const SizedBox(height:12),const Text('Everything you need,\nin one marketplace.',style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w800,height:1.15)),
        const SizedBox(height:8),const Text('Shop local. Live better.',style:TextStyle(color:Colors.white70,fontSize:12))
      ])),const Text('🛍️',style:TextStyle(fontSize:65))])))),
    SliverToBoxAdapter(child:SizedBox(height:76,child:ListView.separated(padding:const EdgeInsets.fromLTRB(20,18,20,4),scrollDirection:Axis.horizontal,itemCount:cats.length,
      separatorBuilder:(_,__)=>const SizedBox(width:9),itemBuilder:(c,i)=>ChoiceChip(label:Text(cats[i]),selected:category==i,onSelected:(_)=>setState(()=>category=i),
      selectedColor:green,backgroundColor:Colors.white,labelStyle:TextStyle(color:category==i?Colors.white:ink,fontWeight:FontWeight.w600),side:BorderSide.none)))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      const Text('Popular near you',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),Text('${shown.length} items',style:const TextStyle(color:Colors.black54))]))),
    SliverPadding(padding:const EdgeInsets.fromLTRB(16,0,16,8),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((c,i)=>_card(shown[i]),childCount:shown.length),
      gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:.73))),
    if (supabaseReady && hasMoreProducts)
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,28),child:Center(child:OutlinedButton.icon(
        onPressed:loadingMoreProducts?null:()=>_loadOnlineProducts(loadMore:true),
        icon:loadingMoreProducts?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.expand_more),
        label:Text(loadingMoreProducts?'Loading...':'Load more products')))))
  ]);

  Widget _productVisual(Product p) {
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    if(local.isNotEmpty && File(local.first).existsSync()) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(local.first),width:double.infinity,height:double.infinity,fit:BoxFit.cover));
    if(remote.isNotEmpty) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(remote.first,width:double.infinity,height:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:44))));
    return const Center(child:Icon(Icons.image_not_supported_outlined,size:48,color:Colors.black38));
  }

  Widget _card(Product p) => InkWell(onTap:()=>_details(p),borderRadius:BorderRadius.circular(18),child:Container(
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.035),blurRadius:12,offset:const Offset(0,4))]),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:Stack(children:[
        Container(width:double.infinity,decoration:const BoxDecoration(color:Color(0xFFF0F5FC),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:_productVisual(p)),
        Positioned(right:5,top:5,child:IconButton(onPressed:()=>setState(()=>saved.contains(p.id)?saved.remove(p.id):saved.add(p.id)),
          icon:Icon(saved.contains(p.id)?Icons.favorite:Icons.favorite_border,color:saved.contains(p.id)?Colors.red:ink)))
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(11,10,11,11),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:ink)),
        Row(children:[const Icon(Icons.location_on_outlined,size:12,color:Colors.black45),Text(p.location,style:const TextStyle(fontSize:10,color:Colors.black54))]),
        const SizedBox(height:8),Row(children:[Expanded(child:Text('$currencyCode ${p.price}',style:const TextStyle(fontWeight:FontWeight.w900,color:green,fontSize:13))),
          InkWell(onTap:()=>add(p),borderRadius:BorderRadius.circular(10),child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.add,color:Colors.white,size:17)))])
      ]))
    ])));

  void _details(Product p) => showModalBottomSheet(context:context,isScrollControlled:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
    builder:(ctx)=>Padding(padding:const EdgeInsets.all(20),child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(p.imagePaths.isNotEmpty || p.imageUrls.isNotEmpty || p.imagePath!=null || p.imageUrl!=null)
        SizedBox(height:230,child:PageView(children:[
          ...((p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!])).map((path)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(path),fit:BoxFit.cover,width:double.infinity)))),
          ...((p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!])).map((url)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(url,fit:BoxFit.cover,width:double.infinity,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:45)))))),
        ])),
      const SizedBox(height:14),Text(p.name,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)),
      Text('TZS ${p.price} • ${p.location}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
      if(p.condition!=null) Padding(padding:const EdgeInsets.only(top:8),child:Chip(label:Text(p.condition!))),
      const SizedBox(height:12),Text(p.description),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty) Padding(padding:const EdgeInsets.only(top:16),child:ProductVideoPlayer(url:p.videoUrl!)),
      const SizedBox(height:20),SizedBox(width:double.infinity,child:FilledButton(onPressed:(){add(p);Navigator.pop(ctx);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Added to cart')));},child:const Text('Add to cart')))
    ]))));

  Widget _saved() => _simpleList('Saved products',myProducts.where((p)=>saved.contains(p.id)).toList(),'No saved products yet');
  Widget _simpleList(String title,List<Product> list,String empty) => Column(children:[
    _header(),Padding(padding:const EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text(title,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(list.isEmpty) Expanded(child:Center(child:Text(empty,style:const TextStyle(color:Colors.black54))))
    else Expanded(child:ListView(children:list.map((p)=>ListTile(leading:Text(p.emoji,style:const TextStyle(fontSize:30)),title:Text(p.name),subtitle:Text('TZS ${p.price} • ${p.location}'),trailing:IconButton(icon:const Icon(Icons.add_shopping_cart,color:green),onPressed:()=>add(p)))).toList()))
  ]);

  Widget _cart() => Column(children:[
    _header(),const Padding(padding:EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text('Your cart',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(cart.isEmpty) const Expanded(child:Center(child:Text('Your cart is empty'))),
    if(cart.isNotEmpty) Expanded(child:ListView(children:myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>ListTile(
      leading:Text(p.emoji,style:const TextStyle(fontSize:30)),title:Text(p.name),subtitle:Text('TZS ${p.price} each'),
      trailing:Row(mainAxisSize:MainAxisSize.min,children:[
        IconButton(onPressed:()=>changeQty(p,-1),icon:const Icon(Icons.remove_circle_outline)),
        Text('${cart[p.id]}'),IconButton(onPressed:()=>changeQty(p,1),icon:const Icon(Icons.add_circle_outline,color:green))
      ]))).toList())),
    if(cart.isNotEmpty) Padding(padding:const EdgeInsets.all(20),child:Column(children:[
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Subtotal',style:TextStyle(fontSize:16)),Text('TZS ${money(total)}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:green))]),
      const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:_checkout,child:const Text('Continue to checkout')))
    ]))
  ]);

  void _checkout() {
    if (countryCode=='KE') {
      showDialog(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Kenya checkout is coming soon'),
        content:const Text('Kenya listings and KES prices are being prepared. Orders, delivery and payment in Kenya will be enabled after the Kenya payment and delivery setup is completed.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('OK'))],
      ));
      return;
    }
    final name=TextEditingController(), phone=TextEditingController(), address=TextEditingController();
    final form=GlobalKey<FormState>();
    final orderImages=<XFile>[];
    var codAgreement=false;
    var fulfillmentMethod='delivery';
    var selectedRegion='Dar es Salaam';
    var selectedDistrict=regionDistricts[selectedRegion]!.first;
    final picker=ImagePicker();
    showModalBottomSheet(context:context,isScrollControlled:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setModalState)=>Padding(padding:EdgeInsets.fromLTRB(20,24,20,MediaQuery.of(ctx).viewInsets.bottom+24),child:Form(key:form,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        const Text('Checkout',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:ink)),
        const SizedBox(height:8),Text('Total: $currencyCode ${money(total)}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
        const SizedBox(height:16),TextFormField(controller:name,decoration:const InputDecoration(labelText:'Full name',border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?'Enter your name':null),
        const SizedBox(height:12),TextFormField(controller:phone,keyboardType:TextInputType.phone,decoration:InputDecoration(labelText:'Phone number',hintText:countryCode=='KE'?'+254...':'+255...',border:const OutlineInputBorder()),validator:(v)=>v==null||v.trim().length<8?'Enter a valid phone number':null),
        const SizedBox(height:16),
        const Text('Delivery option',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'delivery',groupValue:fulfillmentMethod,title:const Text('Delivery to my address'),subtitle:const Text('Choose your region and district'),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'pickup',groupValue:fulfillmentMethod,title:const Text('Pickup from seller'),subtitle:const Text('I will collect the item myself'),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        if(fulfillmentMethod=='delivery') ...[
          const SizedBox(height:8),
          DropdownButtonFormField<String>(value:selectedRegion,isExpanded:true,decoration:const InputDecoration(labelText:'Region (Mkoa)'),items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedRegion=v??regions.first; selectedDistrict=regionDistricts[selectedRegion]!.first; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedDistrict,isExpanded:true,decoration:const InputDecoration(labelText:'District / Area (Wilaya)'),items:(regionDistricts[selectedRegion]??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setModalState(()=>selectedDistrict=v??selectedDistrict)),
          const SizedBox(height:12),
          TextFormField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Street, neighbourhood or landmark (optional)',hintText:'e.g. Mbezi, Sinza, Kariakoo')),
        ] else
          const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('No delivery address is needed for pickup.',style:TextStyle(color:Colors.black54))),
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:() async { final picked=await picker.pickMultiImage(imageQuality:82,maxWidth:1600); if(picked.isNotEmpty) { final saved=await Future.wait(picked.map(_persistPickedImage)); setModalState(() { orderImages.addAll(saved.map((path)=>XFile(path))); }); } },icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Attach photos (${orderImages.length})')),
        if(orderImages.isNotEmpty) SizedBox(height:86,child:ListView(scrollDirection:Axis.horizontal,children:orderImages.map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(x.path),width:86,height:86,fit:BoxFit.cover)))).toList())),
        const SizedBox(height:16),
        const Text('Payment method',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        const ListTile(
          contentPadding:EdgeInsets.zero,
          leading:Icon(Icons.payments_outlined,color:green),
          title:Text('Cash on delivery'),
          subtitle:Text('Available when you and the seller agree. Pay the seller when the order arrives.'),
        ),
        const ListTile(
          contentPadding:EdgeInsets.zero,
          leading:Icon(Icons.lock_outline,color:Colors.blueGrey),
          title:Text('Online payment'),
          subtitle:Text('M-Pesa • Tigo Pesa • NMB • Cards — being connected'),
        ),
        StatefulBuilder(builder:(context,setAgreement)=>CheckboxListTile(
          contentPadding:EdgeInsets.zero,
          value:codAgreement,
          onChanged:(value)=>setAgreement(()=>codAgreement=value??false),
          controlAffinity:ListTileControlAffinity.leading,
          title:const Text('I agree to pay the seller on delivery'),
        )),
        const SizedBox(height:12),
        SizedBox(width:double.infinity,child:FilledButton(
          onPressed:codAgreement?(){
            if(!form.currentState!.validate())return;
            final destination=fulfillmentMethod=='pickup'?'Pickup from seller':'$selectedRegion, $selectedDistrict${address.text.trim().isEmpty?'':', ${address.text.trim()}'}';
            _submitOrder(ctx,form,name,phone,address,orderImages,destination);
          }:null,
          child:const Text('Place COD order'),
        ))
      ]))))));
  }

  Future<void> _submitOrder(BuildContext sheetContext, GlobalKey<FormState> form, TextEditingController name, TextEditingController phone, TextEditingController address, List<XFile> orderImages, String deliveryAddress) async {
    if (!form.currentState!.validate()) return;
    if (!supabaseReady) {
      final itemSummary = myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setState(() { orders.insert(0,LocalOrder('ST-' + DateTime.now().millisecondsSinceEpoch.toString(),name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList())); cart.clear(); tab=3; });
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Order saved on this phone only. Online service is not active yet.')));
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in from Account before placing an online order.')));
      return;
    }
    final selected = myProducts.where((p)=>cart.containsKey(p.id)).toList();
    final uuidPattern = RegExp(r'^[0-9a-fA-F-]{36}');
    if (selected.isEmpty || selected.any((p)=>p.id.length != 36 || !uuidPattern.hasMatch(p.id))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Please choose products published in the online marketplace.')));
      return;
    }
    try {
      // The database creates the order and its items atomically.
      // A later photo-upload problem must not make the customer retry
      // and accidentally create a duplicate order.
      final orderId = await Supabase.instance.client.rpc('place_marketplace_order',params:{
        'p_customer_name':name.text.trim(),
        'p_customer_phone':phone.text.trim(),
        'p_delivery_address':deliveryAddress,
        'p_items':selected.map((p)=>{'product_id':p.id,'quantity':cart[p.id]}).toList()
      });
      final orderNumberResult = await Supabase.instance.client.rpc(
        'get_my_order_number',
        params: {'p_order_id': orderId.toString()},
      );
      final orderNumber = orderNumberResult?.toString() ?? '';
      if (orderNumber.isEmpty || orderNumber == 'null') {
        throw Exception('Your order was submitted, but its reference code could not be retrieved. Please open My Orders or contact support before placing it again.');
      }

      var photosUploaded = true;
      for (final photo in orderImages) {
        try {
          final ext = photo.path.split('.').last.toLowerCase();
          final objectPath = user.id + '/' + orderId.toString() + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
          await Supabase.instance.client.storage.from('sokotena-order-photos').uploadBinary(objectPath,await File(photo.path).readAsBytes());
        } catch (photoError) {
          photosUploaded = false;
          debugPrint('SokoLink order photo upload failed: $photoError');
        }
      }

      final itemSummary = selected.map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setState(() { orders.insert(0,LocalOrder(orderNumber,name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList(),online:true)); cart.clear(); tab=3; });
      await _loadOnlineOrders();
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Order confirmed'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your order reference code is:'),
                const SizedBox(height: 12),
                SelectableText(orderNumber, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: green)),
                if (!photosUploaded) ...[
                  const SizedBox(height: 12),
                  const Text('One or more attached photos could not be uploaded.'),
                ],
              ],
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
          ),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Order could not be submitted: ' + e.toString())));
    }
  }
  Widget _orders() {
    final orderCards = orders.map((order) {
      final photoWidgets = order.imagePaths
          .where((path) => File(path).existsSync())
          .map((path) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(path),
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              ))
          .toList();

      return Card(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.number,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: green,
                ),
              ),
              Text(order.items),
              const SizedBox(height: 6),
              Text('TZS ${order.total} • Cash on delivery'),
              Text('Delivery: ${order.address}'),
              Text('Contact: ${order.phone}'),
              if (photoWidgets.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: photoWidgets,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                order.online ? 'COD order — payment due on delivery.' : 'Local draft — not submitted.',
                style: TextStyle(fontSize: 11, color: Colors.deepOrange),
              ),
            ],
          ),
        ),
      );
    }).toList();

    return Column(
      children: [
        _header(),
        const Padding(
          padding: EdgeInsets.all(20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'My orders',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ),
        ),
        if (orders.isEmpty)
          const Expanded(
            child: Center(child: Text('No orders yet')),
          )
        else
          Expanded(
            child: ListView(children: orderCards),
          ),
      ],
    );
  }

  Widget _account() => SingleChildScrollView(child: Column(children:[
    _header(),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_testServerConnection,icon:const Icon(Icons.network_check),label:Text(tr('Test server connection'))))),const SizedBox(height:30),const CircleAvatar(radius:38,backgroundColor:Color(0xFFE0EFE4),child:Icon(Icons.person,color:green,size:42)),
    const SizedBox(height:12),Text(tr('Welcome to SokoLink'),style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:ink)),
    Padding(padding:const EdgeInsets.all(12),child:Text(!supabaseReady ? 'Online account service is not configured yet.' : Supabase.instance.client.auth.currentUser == null ? 'Sign in with your email address to place orders and manage your account.' : 'Signed in: ${Supabase.instance.client.auth.currentUser!.email ?? ''}',textAlign:TextAlign.center)),
    if (supabaseReady && Supabase.instance.client.auth.currentUser == null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_emailSignIn,icon:const Icon(Icons.email_outlined),label:Text(tr('Sign in with email'))))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:OutlinedButton.icon(onPressed:() async { await Supabase.instance.client.auth.signOut(); if(mounted) setState((){}); },icon:const Icon(Icons.logout),label:Text(tr('Sign out')))),
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Language'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:DropdownButtonFormField<String>(
      value:appLanguage,decoration:const InputDecoration(filled:true,fillColor:Colors.white,border:OutlineInputBorder()),
      items:const [DropdownMenuItem(value:'en',child:Text('English')),DropdownMenuItem(value:'sw',child:Text('Kiswahili')),DropdownMenuItem(value:'fr',child:Text('Français')),DropdownMenuItem(value:'ar',child:Text('العربية'))],
      onChanged:(v){if(v!=null)_setLanguage(v);}
    )),
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Choose your background'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Wrap(spacing:8,runSpacing:8,children:[
      ChoiceChip(label:Text(tr('Classic Tanzania')),selected:backgroundStyle==0,onSelected:(_)=>_setBackground(0),avatar:const Icon(Icons.flag,color:green)),
      ChoiceChip(label:Text(tr('Green & Blue')),selected:backgroundStyle==1,onSelected:(_)=>_setBackground(1),avatar:const Icon(Icons.palette_outlined,color:flagBlue)),
      ChoiceChip(label:Text(tr('Soft Gradient')),selected:backgroundStyle==2,onSelected:(_)=>_setBackground(2),avatar:const Icon(Icons.gradient,color:gold)),
    ])),
    const ListTile(leading:Icon(Icons.business_outlined,color:green),title:Text('AUTOMAN BEY COMPANY LIMITED')),
    ListTile(leading:const Icon(Icons.location_on_outlined,color:green),title:Text(countryName)),
    const SizedBox(height:12),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_requestSellerAccess,icon:const Icon(Icons.storefront_outlined),label:const Text('Request seller access')))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_addProduct,icon:const Icon(Icons.add_box_outlined),label:Text(tr('Add a product'))))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:()=>setState(()=>tab=0),icon:const Icon(Icons.storefront_outlined),label:Text('View my shop (${myProducts.length} products)')))),
    const Padding(padding:EdgeInsets.all(16),child:Text('Online products are shared with customers. Seller access is granted securely by the company.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54)))
  ]));

  Future<void> _requestSellerAccess() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in with your email before requesting seller access.')));
      return;
    }
    final business = TextEditingController();
    final phone = TextEditingController();
    final area = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Become a SokoLink seller'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Send your details. The SokoLink team will review your request before seller access is granted.'),
          const SizedBox(height: 12),
          TextFormField(controller: business, decoration: const InputDecoration(labelText: 'Name / business name'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your name or business name' : null),
          TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contact phone'), validator: (v) => v == null || v.trim().length < 8 ? 'Enter a valid phone number' : null),
          TextFormField(controller: area, decoration: const InputDecoration(labelText: 'City / area'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your area' : null),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            final client = Supabase.instance.client;
            final previous = await client.from('seller_applications').select('status').eq('user_id', user.id).maybeSingle();
            if (previous != null) {
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              final status = (previous['status'] ?? 'pending').toString();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'approved' ? 'Seller access is already approved.' : status == 'rejected' ? 'Your request was declined. Please contact support.' : 'Your seller request is awaiting review.')));
              return;
            }
            await client.from('seller_applications').insert({
              'user_id': user.id,
              'business_name': business.text.trim(),
              'contact_phone': phone.text.trim(),
              'location': area.text.trim(),
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seller request submitted for review.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit seller request. Please try again after the seller database update is applied.')));
          }
        }, child: const Text('Submit request')),
      ],
    ));
  }

  Future<void> _testServerConnection() async {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Supabase URL or public key is missing from this build.')));
      return;
    }
    showDialog(context:context,barrierDismissible:false,builder:(ctx)=>const AlertDialog(
      content:Row(children:[CircularProgressIndicator(),SizedBox(width:16),Expanded(child:Text('Testing internet, Supabase, and authentication service...'))]),
    ));
    final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
    final results=<String>[];
    Future<void> check(String label, Uri uri, {bool withApiKey=false}) async {
      try {
        final addresses=await InternetAddress.lookup(uri.host).timeout(const Duration(seconds:12));
        final ips=addresses.map((a)=>a.address).join(', ');
        final request=await client.getUrl(uri).timeout(const Duration(seconds:12));
        if(withApiKey) request.headers.set('apikey',supabaseAnonKey);
        final response=await request.close().timeout(const Duration(seconds:15));
        final body=await response.transform(utf8.decoder).join().timeout(const Duration(seconds:8));
        results.add('$label: HTTP ${response.statusCode}\nIP: $ips\nResponse: ${body.length>250?body.substring(0,250):body}');
      } catch(e) {
        results.add('$label: FAILED\n${e.runtimeType}: $e');
      }
    }
    await check('General internet (example.com)',Uri.parse('https://example.com'));
    await check('Supabase server root',Uri.parse(supabaseUrl));
    final authSettingsUri=Uri.parse(supabaseUrl.replaceFirst(RegExp(r'/+$'), '') + '/auth/v1/settings');
    await check('Supabase Auth service + public API key',authSettingsUri,withApiKey:true);
    client.close(force:true);
    if(!mounted) return;
    Navigator.of(context,rootNavigator:true).pop();
    await showDialog(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('SokoLink connection test'),
      content:SingleChildScrollView(child:SelectableText(results.join('\n\n'))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))],
    ));
  }

  Future<void> _emailSignIn() async {
    final email = TextEditingController();
    final password = TextEditingController();
    final form = GlobalKey<FormState>();
    bool createAccount = false;
    bool busy = false;
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(createAccount ? 'Create your SokoLink account' : 'Sign in to SokoLink'),
      content:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(controller:email,keyboardType:TextInputType.emailAddress,autofillHints:const [AutofillHints.email],decoration:const InputDecoration(labelText:'Email address',hintText:'name@example.com'),validator:(v)=>v==null||!v.trim().contains('@')?'Enter a valid email address':null),
        const SizedBox(height:12),
        TextFormField(controller:password,obscureText:true,autofillHints:const [AutofillHints.password],decoration:const InputDecoration(labelText:'Password'),validator:(v)=>v==null||v.length<6?'Use at least 6 characters':null),
        const SizedBox(height:10),
        TextButton(onPressed:busy?null:()=>setDialog(()=>createAccount=!createAccount),child:Text(createAccount?'Already have an account? Sign in':'New to SokoLink? Create an account'))
      ])),
      actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:busy?null:() async {
        if(!form.currentState!.validate()) return;
        setDialog(()=>busy=true);
        try {
          if(createAccount) {
            final response = await Supabase.instance.client.auth.signUp(email:email.text.trim(),password:password.text);
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) {
              await _loadOnlineProducts();
              await _loadOnlineOrders();
              setState((){});
              final needsEmailConfirmation = response.session == null;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(needsEmailConfirmation?'Account created. Check your email to confirm it, then sign in.':'Your SokoLink account has been created and you are signed in.')));
            }
          } else {
            await Supabase.instance.client.auth.signInWithPassword(email:email.text.trim(),password:password.text);
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) { await _loadOnlineProducts(); await _loadOnlineOrders(); setState((){}); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('You are signed in to SokoLink.'))); }
          }
        } catch(e) {
          setDialog(()=>busy=false);
          if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Account sign-in failed: $e')));
        }
      },child:Text(busy?'Please wait...':createAccount?'Create account':'Sign in'))]
    )));
  }

  Future<void> _addProduct() async {
    final name=TextEditingController(),price=TextEditingController(),description=TextEditingController();
    String location=defaultCity;
    String category='Phones & Tablets',condition='Used - Good condition';
    final photos=<XFile>[]; XFile? video;
    final picker=ImagePicker(); final form=GlobalKey<FormState>();
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Create a used-item listing'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        OutlinedButton.icon(onPressed:() async {final files=await picker.pickMultiImage(imageQuality:82,maxWidth:1600);if(files.isNotEmpty)setDialog(()=>photos.addAll(files.take(10-photos.length)));},icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Add photos (${photos.length}/10)')),
        if(photos.isNotEmpty) SizedBox(height:90,child:ListView(scrollDirection:Axis.horizontal,children:List.generate(photos.length,(i)=>Padding(padding:const EdgeInsets.only(right:8),child:Stack(children:[ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(photos[i].path),width:82,height:82,fit:BoxFit.cover)),Positioned(right:0,top:0,child:InkWell(onTap:()=>setDialog(()=>photos.removeAt(i)),child:const CircleAvatar(radius:11,backgroundColor:Colors.black54,child:Icon(Icons.close,size:14,color:Colors.white))))]))))),
        OutlinedButton.icon(onPressed:() async {final f=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(seconds:60));if(f!=null)setDialog(()=>video=f);},icon:const Icon(Icons.video_library_outlined),label:Text(video==null?'Add video (up to 60 seconds)':'Video selected • change video')),
        if(video!=null) Text(video!.name,style:const TextStyle(fontSize:11,color:green)),
        TextFormField(controller:name,decoration:const InputDecoration(labelText:'Item title'),validator:(v)=>v==null||v.trim().isEmpty?'Enter item title':null),
        TextFormField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Price (TZS)'),validator:(v)=>v==null||int.tryParse(v.replaceAll(',','').trim())==null?'Enter valid price':null),
        DropdownButtonFormField<String>(value:location,decoration:const InputDecoration(labelText:'Region'),isExpanded:true,items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setDialog(()=>location=v??'Dar es Salaam')),
        TextFormField(controller:description,maxLines:3,decoration:const InputDecoration(labelText:'Description')),
        const SizedBox(height:8),DropdownButtonFormField<String>(value:condition,decoration:const InputDecoration(labelText:'Item condition'),items:['New','Used - Like new','Used - Excellent condition','Used - Good condition','Used - Fair condition','Needs repair'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setDialog(()=>condition=v??'Used - Good condition')),
        DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'Category'),isExpanded:true,items:cats.where((v)=>v!='All').map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setDialog(()=>category=v??'Other')),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:() async {
        if(!form.currentState!.validate())return;
        if(photos.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('At least one real item photo is required.')));return;}
        final amount=int.parse(price.text.replaceAll(',','').trim());
        final user=supabaseReady?Supabase.instance.client.auth.currentUser:null;
        if(supabaseReady&&user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in first to publish a listing.')));return;}
        if(supabaseReady){
          try{
            final profile=await Supabase.instance.client.from('profiles').select('role').eq('id',user!.id).maybeSingle();
            if(profile==null||!['seller','admin'].contains(profile['role'])){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Seller access has not yet been approved.')));return;}
            final urls=<String>[];
            for(final photo in photos){
              final ext=photo.path.split('.').last.toLowerCase();
              final path='${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(photo.path).readAsBytes());
              urls.add(Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path));
            }
            String? videoUrl;
            if(video!=null){
              final ext=video!.path.split('.').last.toLowerCase();
              final path='${user.id}/videos/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(video!.path).readAsBytes(),fileOptions:FileOptions(contentType:ext=='mov'?'video/quicktime':'video/mp4'));
              videoUrl=Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path);
            }
            final row=await Supabase.instance.client.from('products').insert({'seller_id':user.id,'name':name.text.trim(),'category':category,'description':description.text.trim(),'price_tzs':amount,'price_amount':amount,'price_currency':currencyCode,'country_code':countryCode,'location':location,'image_url':urls.first,'image_urls':urls,'video_url':videoUrl,'condition':condition,'emoji':'🛍️','is_active':true}).select().single();
            final product=Product(row['id'].toString(),row['name'],row['category'],row['emoji'],row['price_amount'].toString(),row['location'],row['description'],imageUrl:urls.first,imageUrls:urls,videoUrl:videoUrl,condition:condition);
            setState(()=>myProducts.insert(0,product));
          }catch(e){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Publishing failed: $e')));return;}
        }else{
          final paths=await Future.wait(photos.map(_persistPickedImage));
          final product=Product('user-${DateTime.now().microsecondsSinceEpoch}',name.text.trim(),category,'🛍️',amount.toString(),location,description.text.trim(),imagePath:paths.first,imagePaths:paths,videoUrl:video?.path,condition:condition);
          setState(()=>myProducts.insert(0,product));await _saveProducts();
        }
        if(ctx.mounted)Navigator.pop(ctx);
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(supabaseReady?'Listing published.':'Listing saved on this phone only.')));
      },child:const Text('Publish listing'))]
    )));
  }
}