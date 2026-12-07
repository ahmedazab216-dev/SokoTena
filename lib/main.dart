import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
bool supabaseReady = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
    supabaseReady = true;
  }
  runApp(const SokoTenaApp());
}

const ink = Color(0xFF142D24);
const green = Color(0xFF16834A);
const cream = Color(0xFFF7F8F4);

class SokoTenaApp extends StatelessWidget {
  const SokoTenaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SokoTena',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(seedColor: green)),
    home: const HomePage(),
  );
}

class Product {
  final String id, name, category, emoji, price, location, description;
  final String? imagePath, imageUrl;
  const Product(this.id, this.name, this.category, this.emoji, this.price, this.location, this.description, {this.imagePath, this.imageUrl});
  Map<String,dynamic> toJson() => {'id':id,'name':name,'category':category,'emoji':emoji,'price':price,'location':location,'description':description,'imagePath':imagePath,'imageUrl':imageUrl};
  factory Product.fromJson(Map<String,dynamic> j) => Product(j['id'],j['name'],j['category'],j['emoji'],j['price'],j['location'],j['description'],imagePath:j['imagePath'],imageUrl:j['imageUrl']);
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
  int tab = 0, category = 0;
  String search = '';
  final Map<String,int> cart = {};
  final Set<String> saved = {};
  final List<LocalOrder> orders = [];
  List<Product> myProducts = [...products];
  bool productsLoaded = false;

  @override
  void initState() { super.initState(); _loadProducts(); }

  Future<void> _loadProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('sokotena_my_products');
    if (raw != null) {
      final decoded = jsonDecode(raw) as List;
      if (mounted) setState(() { myProducts = decoded.map((e)=>Product.fromJson(Map<String,dynamic>.from(e))).toList(); productsLoaded = true; });
    } else if (mounted) { setState(()=>productsLoaded=true); }
    await _loadOnlineProducts();
  }

  Future<void> _loadOnlineProducts() async {
    if (!supabaseReady) return;
    try {
      final rows = await Supabase.instance.client.from('products').select().eq('is_active', true).order('created_at', ascending: false);
      final online = rows.map<Product>((row) => Product(
        row['id'].toString(), row['name'] ?? '', row['category'] ?? 'Other', row['emoji'] ?? '🛍️',
        (row['price_tzs'] ?? 0).toString(), row['location'] ?? '', row['description'] ?? '',
        imageUrl: row['image_url'] as String?,
      )).toList();
      if (mounted && online.isNotEmpty) setState(() { myProducts = online; });
    } catch (e) {
      debugPrint('SokoTena online products: $e');
    }
  }

  Future<void> _saveProducts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sokotena_my_products', jsonEncode(myProducts.map((p)=>p.toJson()).toList()));
  }
  final cats = ['All','Groceries','Electronics','Fashion','Home'];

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
    body: SafeArea(child: tab==0 ? _shop() : tab==1 ? _saved() : tab==2 ? _cart() : tab==3 ? _orders() : _account()),
    bottomNavigationBar: NavigationBar(selectedIndex:tab,backgroundColor:Colors.white,
      onDestinationSelected:(i)=>setState(()=>tab=i),
      destinations:[
        const NavigationDestination(icon:Icon(Icons.storefront_outlined),selectedIcon:Icon(Icons.storefront),label:'Shop'),
        const NavigationDestination(icon:Icon(Icons.favorite_border),selectedIcon:Icon(Icons.favorite),label:'Saved'),
        NavigationDestination(icon:Badge(label:Text('$cartCount'),isLabelVisible:cartCount>0,child:const Icon(Icons.shopping_bag_outlined)),label:'Cart'),
        const NavigationDestination(icon:Icon(Icons.receipt_long_outlined),label:'Orders'),
        const NavigationDestination(icon:Icon(Icons.person_outline),label:'Account'),
      ]),
  );

  Widget _header() => Padding(padding:const EdgeInsets.fromLTRB(20,16,20,12),child:Row(children:[
    Container(width:46,height:46,decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(15)),child:const Icon(Icons.shopping_basket_rounded,color:Colors.white,size:27)),
    const SizedBox(width:11),
    const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('SokoTena',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:ink)),
      Text('Your market. Your choice.',style:TextStyle(fontSize:11,color:Colors.black54))
    ])),
    const Text('Tanzania 🇹🇿',style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:ink))
  ]));

  Widget _shop() => CustomScrollView(slivers:[
    SliverToBoxAdapter(child:_header()),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,4,20,16),child:TextField(onChanged:(v)=>setState(()=>search=v),
      decoration:InputDecoration(hintText:'Search products...',prefixIcon:const Icon(Icons.search,color:green),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none))))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Container(padding:const EdgeInsets.all(20),
      decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF155D3A),Color(0xFF23975A)]),borderRadius:BorderRadius.circular(22)),
      child:const Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('WELCOME TO SOKOTENA',style:TextStyle(color:Colors.white70,fontSize:9,fontWeight:FontWeight.bold,letterSpacing:1)),
        SizedBox(height:12),Text('Everything you need,\nin one marketplace.',style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w800,height:1.15)),
        SizedBox(height:8),Text('Shop local. Live better.',style:TextStyle(color:Colors.white70,fontSize:12))
      ])),Text('🛍️',style:TextStyle(fontSize:65))])))),
    SliverToBoxAdapter(child:SizedBox(height:76,child:ListView.separated(padding:const EdgeInsets.fromLTRB(20,18,20,4),scrollDirection:Axis.horizontal,itemCount:cats.length,
      separatorBuilder:(_,__)=>const SizedBox(width:9),itemBuilder:(c,i)=>ChoiceChip(label:Text(cats[i]),selected:category==i,onSelected:(_)=>setState(()=>category=i),
      selectedColor:green,backgroundColor:Colors.white,labelStyle:TextStyle(color:category==i?Colors.white:ink,fontWeight:FontWeight.w600),side:BorderSide.none)))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      const Text('Popular near you',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),Text('${shown.length} items',style:const TextStyle(color:Colors.black54))]))),
    SliverPadding(padding:const EdgeInsets.fromLTRB(16,0,16,24),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((c,i)=>_card(shown[i]),childCount:shown.length),
      gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:.73)))
  ]);

  Widget _productVisual(Product p) {
    if (p.imagePath != null && File(p.imagePath!).existsSync()) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(p.imagePath!),width:double.infinity,height:double.infinity,fit:BoxFit.cover));
    if (p.imageUrl != null && p.imageUrl!.isNotEmpty) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(p.imageUrl!,width:double.infinity,height:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Center(child:Text(p.emoji,style:const TextStyle(fontSize:58)))));
    return Center(child:Text(p.emoji,style:const TextStyle(fontSize:58)));
  }

  Widget _card(Product p) => InkWell(onTap:()=>_details(p),borderRadius:BorderRadius.circular(18),child:Container(
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.035),blurRadius:12,offset:const Offset(0,4))]),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:Stack(children:[
        Container(width:double.infinity,decoration:const BoxDecoration(color:Color(0xFFF1F5EF),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:_productVisual(p)),
        Positioned(right:5,top:5,child:IconButton(onPressed:()=>setState(()=>saved.contains(p.id)?saved.remove(p.id):saved.add(p.id)),
          icon:Icon(saved.contains(p.id)?Icons.favorite:Icons.favorite_border,color:saved.contains(p.id)?Colors.red:ink)))
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(11,10,11,11),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:ink)),
        Row(children:[const Icon(Icons.location_on_outlined,size:12,color:Colors.black45),Text(p.location,style:const TextStyle(fontSize:10,color:Colors.black54))]),
        const SizedBox(height:8),Row(children:[Expanded(child:Text('TZS ${p.price}',style:const TextStyle(fontWeight:FontWeight.w900,color:green,fontSize:13))),
          InkWell(onTap:()=>add(p),borderRadius:BorderRadius.circular(10),child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.add,color:Colors.white,size:17)))])
      ]))
    ])));

  void _details(Product p) => showModalBottomSheet(context:context,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
    builder:(ctx)=>Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      SizedBox(height:170,width:double.infinity,child:p.imagePath != null && File(p.imagePath!).existsSync() ? ClipRRect(borderRadius:BorderRadius.circular(16),child:Image.file(File(p.imagePath!),fit:BoxFit.cover)) : p.imageUrl != null && p.imageUrl!.isNotEmpty ? ClipRRect(borderRadius:BorderRadius.circular(16),child:Image.network(p.imageUrl!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Center(child:Text(p.emoji,style:const TextStyle(fontSize:76))))) : Center(child:Text(p.emoji,style:const TextStyle(fontSize:76)))),const SizedBox(height:12),Text(p.name,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)),
      Text('TZS ${p.price}  •  ${p.location}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),const SizedBox(height:12),Text(p.description),
      const SizedBox(height:20),SizedBox(width:double.infinity,child:FilledButton(onPressed:(){add(p);Navigator.pop(ctx);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Added to cart')));},
        child:const Text('Add to cart')))
    ])));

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
    final name=TextEditingController(), phone=TextEditingController(), address=TextEditingController();
    final form=GlobalKey<FormState>();
    final orderImages=<XFile>[];
    final picker=ImagePicker();
    showModalBottomSheet(context:context,isScrollControlled:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setModalState)=>Padding(padding:EdgeInsets.fromLTRB(20,24,20,MediaQuery.of(ctx).viewInsets.bottom+24),child:Form(key:form,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        const Text('Checkout',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:ink)),
        const SizedBox(height:8),Text('Total: TZS ${money(total)}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
        const SizedBox(height:16),TextFormField(controller:name,decoration:const InputDecoration(labelText:'Full name',border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?'Enter your name':null),
        const SizedBox(height:12),TextFormField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone number',hintText:'+255...',border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().length<8?'Enter a valid phone number':null),
        const SizedBox(height:12),TextFormField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'Delivery address / area',border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?'Enter your delivery location':null),
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:() async { final picked=await picker.pickMultiImage(imageQuality:82,maxWidth:1600); if(picked.isNotEmpty) { final saved=await Future.wait(picked.map(_persistPickedImage)); setModalState(() { orderImages.addAll(saved.map((path)=>XFile(path))); }); } },icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Attach photos (${orderImages.length})')),
        if(orderImages.isNotEmpty) SizedBox(height:86,child:ListView(scrollDirection:Axis.horizontal,children:orderImages.map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(x.path),width:86,height:86,fit:BoxFit.cover)))).toList())),
        const SizedBox(height:12),const ListTile(contentPadding:EdgeInsets.zero,leading:Icon(Icons.payments_outlined,color:green),title:Text('Cash on delivery'),subtitle:Text('Pay the seller when your order arrives')),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:()=>_submitOnlineOrder(ctx,form,name,phone,address,orderImages),child:const Text('Place order')))
      ]))))));
  }

  Future<void> _submitOnlineOrder(BuildContext sheetContext, GlobalKey<FormState> form, TextEditingController name, TextEditingController phone, TextEditingController address, List<XFile> orderImages) async {
    if (!form.currentState!.validate()) return;
    if (!supabaseReady || Supabase.instance.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Please sign in from Account before placing an online order.')));
      return;
    }
    final user = Supabase.instance.client.auth.currentUser!;
    final selected = myProducts.where((p)=>cart.containsKey(p.id)).toList();
    final uuidPattern = RegExp(r'^[0-9a-fA-F-]{36}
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
                order.online ? 'Submitted to the SokoTena marketplace.' : 'Saved on this device only.',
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

  Widget _account() => Column(children:[
    _header(),const SizedBox(height:30),const CircleAvatar(radius:38,backgroundColor:Color(0xFFE0EFE4),child:Icon(Icons.person,color:green,size:42)),
    const SizedBox(height:12),const Text('Welcome to SokoTena',style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:ink)),
    Padding(padding:const EdgeInsets.all(12),child:Text(!supabaseReady ? 'Online account service is not configured yet.' : Supabase.instance.client.auth.currentUser == null ? 'Sign in with your Tanzanian phone number to place orders and manage your account.' : 'Signed in: ${Supabase.instance.client.auth.currentUser!.phone ?? ''}',textAlign:TextAlign.center)),
    if (supabaseReady && Supabase.instance.client.auth.currentUser == null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_phoneSignIn,icon:const Icon(Icons.phone_android),label:const Text('Sign in with phone')))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:() async { await Supabase.instance.client.auth.signOut(); if(mounted) setState((){}); },icon:const Icon(Icons.logout),label:const Text('Sign out')))),
    const ListTile(leading:Icon(Icons.business_outlined,color:green),title:Text('AUTOMAN BEY COMPANY LIMITED')),
    const ListTile(leading:Icon(Icons.location_on_outlined,color:green),title:Text('Tanzania')),
    const SizedBox(height:12),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_addProduct,icon:const Icon(Icons.add_box_outlined),label:const Text('Add a product')))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:()=>setState(()=>tab=0),icon:const Icon(Icons.storefront_outlined),label:Text('View my shop (${myProducts.length} products)')))),
    const Padding(padding:EdgeInsets.all(16),child:Text('Online products are shared with customers. Seller access is granted securely by the company.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54)))
  ]);

  Future<void> _phoneSignIn() async {
    final phone = TextEditingController(text:'+255');
    final otp = TextEditingController();
    final form = GlobalKey<FormState>();
    bool codeSent = false;
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(codeSent ? 'Enter verification code' : 'Sign in to SokoTena'),
      content:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        if(!codeSent) TextFormField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone number',hintText:'+2557...'),validator:(v)=>v==null||v.trim().length<9?'Enter a valid phone number':null)
        else TextFormField(controller:otp,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'SMS verification code'),validator:(v)=>v==null||v.trim().length<4?'Enter the code':null),
        const SizedBox(height:8),const Text('A text message may be sent. Your number must be able to receive SMS.',style:TextStyle(fontSize:11,color:Colors.black54))
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:() async {
        if(!form.currentState!.validate()) return;
        try {
          if(!codeSent) {
            await Supabase.instance.client.auth.signInWithOtp(phone:phone.text.trim());
            setDialog(()=>codeSent=true);
          } else {
            await Supabase.instance.client.auth.verifyOTP(phone:phone.text.trim(),token:otp.text.trim(),type:OtpType.sms);
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) { await _loadOnlineProducts(); setState((){}); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Phone verified. You are signed in.'))); }
          }
        } catch(e) {
          if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Sign-in failed: $e')));
        }
      },child:Text(codeSent?'Verify':'Send code'))]
    )));
  }

  Future<void> _addProduct() async {
    final name=TextEditingController(), price=TextEditingController(), location=TextEditingController(text:'Dar es Salaam'), description=TextEditingController();
    String category='Groceries', emoji='🛍️';
    String? imagePath;
    final picker=ImagePicker();
    final form=GlobalKey<FormState>();
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Add a product'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        OutlinedButton.icon(onPressed:() async { final picked=await picker.pickImage(source:ImageSource.gallery,imageQuality:82,maxWidth:1600); if(picked!=null) { final savedPath=await _persistPickedImage(picked); setDialog(()=>imagePath=savedPath); } },icon:const Icon(Icons.add_photo_alternate_outlined),label:const Text('Choose product photo')),
        if(imagePath!=null) Padding(padding:const EdgeInsets.only(bottom:10),child:ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.file(File(imagePath!),height:120,width:double.infinity,fit:BoxFit.cover))),
        TextFormField(controller:name,decoration:const InputDecoration(labelText:'Product name'),validator:(v)=>v==null||v.trim().isEmpty?'Enter product name':null),
        TextFormField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Price (TZS)'),validator:(v)=>v==null||int.tryParse(v.replaceAll(',','').trim())==null?'Enter a valid price':null),
        TextFormField(controller:location,decoration:const InputDecoration(labelText:'Seller location')),
        TextFormField(controller:description,decoration:const InputDecoration(labelText:'Description')),
        const SizedBox(height:10),DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'Category'),items:['Groceries','Electronics','Fashion','Home'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setDialog(()=>category=v??'Groceries')),
        const SizedBox(height:10),DropdownButtonFormField<String>(value:emoji,decoration:const InputDecoration(labelText:'Product icon'),items:['🛍️','🍅','🍌','🥑','📱','🎧','👕','👟','🪑','🥤'].map((v)=>DropdownMenuItem(value:v,child:Text(v,style:const TextStyle(fontSize:22)))).toList(),onChanged:(v)=>setDialog(()=>emoji=v??'🛍️')),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:() async {
        if(!form.currentState!.validate()) return;
        final rawPrice=int.parse(price.text.replaceAll(',','').trim());
        final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
        if (supabaseReady && user == null) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in first to publish a product.')));
          return;
        }
        if (supabaseReady) {
          try {
            final profile = await Supabase.instance.client.from('profiles').select('role').eq('id',user!.id).maybeSingle();
            if (profile == null || !['seller','admin'].contains(profile['role'])) {
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Seller access has not yet been approved for this account.')));
              return;
            }
            String? publicImageUrl;
            if (imagePath != null) {
              final file = File(imagePath!);
              final ext = imagePath!.split('.').last.toLowerCase();
              final objectPath = user.id + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(objectPath,await file.readAsBytes());
              publicImageUrl = Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(objectPath);
            }
            final row = await Supabase.instance.client.from('products').insert({
              'seller_id':user.id,'name':name.text.trim(),'category':category,'description':description.text.trim(),
              'price_tzs':rawPrice,'location':location.text.trim().isEmpty?'Dar es Salaam':location.text.trim(),
              'image_url':publicImageUrl,'emoji':emoji,'is_active':true
            }).select().single();
            final onlineProduct = Product(row['id'].toString(),row['name'],row['category'],row['emoji'],row['price_tzs'].toString(),row['location'],row['description'],imageUrl:row['image_url'] as String?);
            setState(()=>myProducts.insert(0,onlineProduct));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Product publishing failed: ' + e.toString())));
            return;
          }
        } else {
          final product=Product('user-' + DateTime.now().microsecondsSinceEpoch.toString(),name.text.trim(),category,emoji,rawPrice.toString(),location.text.trim().isEmpty?'Dar es Salaam':location.text.trim(),description.text.trim(),imagePath:imagePath);
          setState(()=>myProducts.insert(0,product));
          await _saveProducts();
        }
        if(ctx.mounted) Navigator.pop(ctx);
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(supabaseReady?'Product published online.':'Product saved on this phone only.')));
      },child:const Text('Save product'))]
    )));
  }
}
);
    if (selected.isEmpty || selected.any((p)=>!uuidPattern.hasMatch(p.id))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Only products published in the online marketplace can be ordered online.')));
      return;
    }
    try {
      final orderId = await Supabase.instance.client.rpc('place_marketplace_order',params:{
        'p_customer_name':name.text.trim(),
        'p_customer_phone':phone.text.trim(),
        'p_delivery_address':address.text.trim(),
        'p_items':selected.map((p)=>{'product_id':p.id,'quantity':cart[p.id]}).toList()
      });
      for (final photo in orderImages) {
        final file = File(photo.path);
        final ext = photo.path.split('.').last.toLowerCase();
        final objectPath = user.id + '/' + orderId.toString() + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
        await Supabase.instance.client.storage.from('sokotena-order-photos').uploadBinary(objectPath,await file.readAsBytes());
      }
      final itemSummary = selected.map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setState(() {
        orders.insert(0,LocalOrder('ST-' + orderId.toString().substring(0,8),name.text.trim(),phone.text.trim(),address.text.trim(),itemSummary,money(total),orderImages.map((x)=>x.path).toList(),online:true));
        cart.clear();
        tab=3;
      });
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Order submitted to SokoTena.')));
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
              const Text(
                'Saved on this device — not sent to a seller.',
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

  Widget _account() => Column(children:[
    _header(),const SizedBox(height:30),const CircleAvatar(radius:38,backgroundColor:Color(0xFFE0EFE4),child:Icon(Icons.person,color:green,size:42)),
    const SizedBox(height:12),const Text('Welcome to SokoTena',style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:ink)),
    Padding(padding:const EdgeInsets.all(12),child:Text(!supabaseReady ? 'Online account service is not configured yet.' : Supabase.instance.client.auth.currentUser == null ? 'Sign in with your Tanzanian phone number to place orders and manage your account.' : 'Signed in: ${Supabase.instance.client.auth.currentUser!.phone ?? ''}',textAlign:TextAlign.center)),
    if (supabaseReady && Supabase.instance.client.auth.currentUser == null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_phoneSignIn,icon:const Icon(Icons.phone_android),label:const Text('Sign in with phone')))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:() async { await Supabase.instance.client.auth.signOut(); if(mounted) setState((){}); },icon:const Icon(Icons.logout),label:const Text('Sign out')))),
    const ListTile(leading:Icon(Icons.business_outlined,color:green),title:Text('AUTOMAN BEY COMPANY LIMITED')),
    const ListTile(leading:Icon(Icons.location_on_outlined,color:green),title:Text('Tanzania')),
    const SizedBox(height:12),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_addProduct,icon:const Icon(Icons.add_box_outlined),label:const Text('Add a product')))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:()=>setState(()=>tab=0),icon:const Icon(Icons.storefront_outlined),label:Text('View my shop (${myProducts.length} products)')))),
    const Padding(padding:EdgeInsets.all(16),child:Text('Online products are shared with customers. Seller access is granted securely by the company.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54)))
  ]);

  Future<void> _phoneSignIn() async {
    final phone = TextEditingController(text:'+255');
    final otp = TextEditingController();
    final form = GlobalKey<FormState>();
    bool codeSent = false;
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(codeSent ? 'Enter verification code' : 'Sign in to SokoTena'),
      content:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        if(!codeSent) TextFormField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone number',hintText:'+2557...'),validator:(v)=>v==null||v.trim().length<9?'Enter a valid phone number':null)
        else TextFormField(controller:otp,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'SMS verification code'),validator:(v)=>v==null||v.trim().length<4?'Enter the code':null),
        const SizedBox(height:8),const Text('A text message may be sent. Your number must be able to receive SMS.',style:TextStyle(fontSize:11,color:Colors.black54))
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:() async {
        if(!form.currentState!.validate()) return;
        try {
          if(!codeSent) {
            await Supabase.instance.client.auth.signInWithOtp(phone:phone.text.trim());
            setDialog(()=>codeSent=true);
          } else {
            await Supabase.instance.client.auth.verifyOTP(phone:phone.text.trim(),token:otp.text.trim(),type:OtpType.sms);
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) { await _loadOnlineProducts(); setState((){}); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Phone verified. You are signed in.'))); }
          }
        } catch(e) {
          if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Sign-in failed: $e')));
        }
      },child:Text(codeSent?'Verify':'Send code'))]
    )));
  }

  Future<void> _addProduct() async {
    final name=TextEditingController(), price=TextEditingController(), location=TextEditingController(text:'Dar es Salaam'), description=TextEditingController();
    String category='Groceries', emoji='🛍️';
    String? imagePath;
    final picker=ImagePicker();
    final form=GlobalKey<FormState>();
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Add a product'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        OutlinedButton.icon(onPressed:() async { final picked=await picker.pickImage(source:ImageSource.gallery,imageQuality:82,maxWidth:1600); if(picked!=null) { final savedPath=await _persistPickedImage(picked); setDialog(()=>imagePath=savedPath); } },icon:const Icon(Icons.add_photo_alternate_outlined),label:const Text('Choose product photo')),
        if(imagePath!=null) Padding(padding:const EdgeInsets.only(bottom:10),child:ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.file(File(imagePath!),height:120,width:double.infinity,fit:BoxFit.cover))),
        TextFormField(controller:name,decoration:const InputDecoration(labelText:'Product name'),validator:(v)=>v==null||v.trim().isEmpty?'Enter product name':null),
        TextFormField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Price (TZS)'),validator:(v)=>v==null||int.tryParse(v.replaceAll(',','').trim())==null?'Enter a valid price':null),
        TextFormField(controller:location,decoration:const InputDecoration(labelText:'Seller location')),
        TextFormField(controller:description,decoration:const InputDecoration(labelText:'Description')),
        const SizedBox(height:10),DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'Category'),items:['Groceries','Electronics','Fashion','Home'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setDialog(()=>category=v??'Groceries')),
        const SizedBox(height:10),DropdownButtonFormField<String>(value:emoji,decoration:const InputDecoration(labelText:'Product icon'),items:['🛍️','🍅','🍌','🥑','📱','🎧','👕','👟','🪑','🥤'].map((v)=>DropdownMenuItem(value:v,child:Text(v,style:const TextStyle(fontSize:22)))).toList(),onChanged:(v)=>setDialog(()=>emoji=v??'🛍️')),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:() async {
        if(!form.currentState!.validate()) return;
        final rawPrice=int.parse(price.text.replaceAll(',','').trim());
        final product=Product('user-\u0024{DateTime.now().microsecondsSinceEpoch}',name.text.trim(),category,emoji,rawPrice.toString(),location.text.trim().isEmpty?'Dar es Salaam':location.text.trim(),description.text.trim(),imagePath:imagePath);
        setState(()=>myProducts.insert(0,product));
        await _saveProducts();
        if(ctx.mounted) Navigator.pop(ctx);
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Product saved on this phone and added to your shop.')));
      },child:const Text('Save product'))]
    )));
  }
}
