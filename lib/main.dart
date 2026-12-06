import 'package:flutter/material.dart';
void main() => runApp(const SokoTenaApp());
const ink = Color(0xFF142D24), green = Color(0xFF16834A), cream = Color(0xFFF7F8F4);
class SokoTenaApp extends StatelessWidget {
 const SokoTenaApp({super.key});
 @override Widget build(BuildContext context) => MaterialApp(title:'SokoTena',debugShowCheckedModeBanner:false,theme:ThemeData(useMaterial3:true,scaffoldBackgroundColor:cream,colorScheme:ColorScheme.fromSeed(seedColor:green)),home:const HomePage());
}
class Product { final String name,category,emoji,price,location; const Product(this.name,this.category,this.emoji,this.price,this.location); }
const products=[
 Product('Fresh Tomatoes','Groceries','🍅','2,500','Kariakoo'),
 Product('Organic Bananas','Groceries','🍌','3,000','Mbezi'),
 Product('Wireless Earbuds','Electronics','🎧','25,000','Posta'),
 Product('Everyday Backpack','Fashion','🎒','18,000','Mwenge'),
 Product('Kitchen Blender','Home','🥤','45,000','Sinza'),
 Product('Fresh Avocados','Groceries','🥑','1,500','Kinyerezi'),
];
class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState()=>_HomePageState(); }
class _HomePageState extends State<HomePage> {
 int cart=0,category=0; String search='';
 final cats=['All','Groceries','Electronics','Fashion','Home'];
 List<Product> get shown=>products.where((p)=>(category==0||p.category==cats[category])&&p.name.toLowerCase().contains(search.toLowerCase())).toList();
 @override Widget build(BuildContext context)=>Scaffold(
 body:SafeArea(child:CustomScrollView(slivers:[
 SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,16,20,12),child:Row(children:[
 Container(width:46,height:46,decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(15)),child:const Icon(Icons.shopping_basket_rounded,color:Colors.white,size:27)),
 const SizedBox(width:11),const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('SokoTena',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:ink)),Text('Your market. Your choice.',style:TextStyle(fontSize:11,color:Colors.black54))])),
 IconButton(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Notifications coming soon.'))),icon:const Icon(Icons.notifications_none,color:ink))
 ]))),
 SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,4,20,16),child:TextField(onChanged:(v)=>setState(()=>search=v),decoration:InputDecoration(hintText:'Search products, shops...',prefixIcon:const Icon(Icons.search,color:green),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none))))),
 SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF155D3A),Color(0xFF23975A)]),borderRadius:BorderRadius.circular(22)),child:Row(children:[
 const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Text('WELCOME TO SOKOTENA',style:TextStyle(color:Colors.white70,fontSize:9,fontWeight:FontWeight.bold,letterSpacing:1)),
 SizedBox(height:12),Text('Everything you need,\nin one marketplace.',style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w800,height:1.15)),
 SizedBox(height:8),Text('Shop local. Live better.',style:TextStyle(color:Colors.white70,fontSize:12))
 ])),const Text('🛍️',style:TextStyle(fontSize:65))
 ])))),
 SliverToBoxAdapter(child:SizedBox(height:76,child:ListView.separated(padding:const EdgeInsets.fromLTRB(20,18,20,4),scrollDirection:Axis.horizontal,itemCount:cats.length,separatorBuilder:(_,__)=>const SizedBox(width:9),itemBuilder:(c,i)=>ChoiceChip(label:Text(cats[i]),selected:category==i,onSelected:(_)=>setState(()=>category=i),selectedColor:green,backgroundColor:Colors.white,labelStyle:TextStyle(color:category==i?Colors.white:ink,fontWeight:FontWeight.w600),side:BorderSide.none)))),
 SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Popular near you',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),Text('${shown.length} items',style:const TextStyle(color:Colors.black54))]))),
 SliverPadding(padding:const EdgeInsets.fromLTRB(16,0,16,100),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((c,i)=>_card(shown[i]),childCount:shown.length),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:.73)))
 ])),
 bottomNavigationBar:NavigationBar(selectedIndex:0,backgroundColor:Colors.white,destinations:[
 const NavigationDestination(icon:Icon(Icons.storefront_outlined),selectedIcon:Icon(Icons.storefront),label:'Shop'),
 const NavigationDestination(icon:Icon(Icons.favorite_border),label:'Saved'),
 NavigationDestination(icon:Badge(label:Text('$cart'),isLabelVisible:cart>0,child:const Icon(Icons.shopping_bag_outlined)),label:'Cart'),
 const NavigationDestination(icon:Icon(Icons.person_outline),label:'Account')
 ],onDestinationSelected:(i){if(i==2)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Your cart has $cart item(s). Checkout will be connected in the next stage.')));else if(i!=0)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('This section is coming in the next update.')));})
 );
 Widget _card(Product p)=>Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.035),blurRadius:12,offset:const Offset(0,4))]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Expanded(child:Container(width:double.infinity,decoration:const BoxDecoration(color:Color(0xFFF1F5EF),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),child:Center(child:Text(p.emoji,style:const TextStyle(fontSize:58))))),
 Padding(padding:const EdgeInsets.fromLTRB(11,10,11,11),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:ink)),
 Row(children:[const Icon(Icons.location_on_outlined,size:12,color:Colors.black45),Text(p.location,style:const TextStyle(fontSize:10,color:Colors.black54))]),
 const SizedBox(height:8),Row(children:[Expanded(child:Text('TZS ${p.price}',style:const TextStyle(fontWeight:FontWeight.w900,color:green,fontSize:13))),InkWell(onTap:()=>setState(()=>cart++),borderRadius:BorderRadius.circular(10),child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.add,color:Colors.white,size:17)))])
 ]))
 ]));
}
