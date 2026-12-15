import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProductOffersPage extends StatefulWidget {
  const ProductOffersPage({super.key});
  @override
  State<ProductOffersPage> createState() => _ProductOffersPageState();
}

class _ProductOffersPageState extends State<ProductOffersPage> {
  final _db = Supabase.instance.client;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<Map<String,dynamic>> _offers = [];
  List<Map<String,dynamic>> _myProducts = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final rows = await _db.from('product_offers')
        .select('id,title,offer_price_tzs,original_price_tzs,ends_at,products!inner(id,name,location,image_url,image_urls,description)')
        .eq('status','active').lte('starts_at',DateTime.now().toUtc().toIso8601String())
        .gt('ends_at',DateTime.now().toUtc().toIso8601String())
        .order('ends_at');
      final user = _db.auth.currentUser;
      var own = <Map<String,dynamic>>[];
      if (user != null) {
        own = List<Map<String,dynamic>>.from(await _db.from('products')
          .select('id,name,price_tzs,price_amount,is_active')
          .eq('seller_id',user.id).eq('is_active',true).order('created_at',ascending:false));
      }
      if (mounted) setState(() { _offers=List<Map<String,dynamic>>.from(rows); _myProducts=own; _loading=false; });
    } catch (e) {
      if (mounted) setState(() { _error='Offers are temporarily unavailable. Please refresh. $e'; _loading=false; });
    }
  }

  Future<void> _createOffer() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in before publishing an offer.')));
      return;
    }
    if (_myProducts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Publish an active product listing first.')));
      return;
    }
    String selected = _myProducts.first['id'].toString();
    final title = TextEditingController();
    final price = TextEditingController();
    int days = 3;
    final result = await showDialog<Map<String,dynamic>>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx,setDialog) => AlertDialog(
        title: const Text('Create a special offer'),
        content: SingleChildScrollView(child: Column(mainAxisSize:MainAxisSize.min,children:[
          DropdownButtonFormField<String>(
            value:selected,
            isExpanded:true,
            decoration:const InputDecoration(labelText:'Your product'),
            items:_myProducts.map((p)=>DropdownMenuItem(value:p['id'].toString(),child:Text(p['name'].toString(),overflow:TextOverflow.ellipsis))).toList(),
            onChanged:(v){if(v!=null)setDialog(()=>selected=v);},
          ),
          TextField(controller:title,maxLength:100,decoration:const InputDecoration(labelText:'Offer headline',hintText:'Weekend special price')),
          TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Offer price (TZS)',hintText:'e.g. 250000')),
          DropdownButtonFormField<int>(
            value:days,
            decoration:const InputDecoration(labelText:'Offer duration'),
            items:const [DropdownMenuItem(value:1,child:Text('24 hours')),DropdownMenuItem(value:3,child:Text('3 days')),DropdownMenuItem(value:7,child:Text('7 days'))],
            onChanged:(v){if(v!=null)setDialog(()=>days=v);},
          ),
          const SizedBox(height:8),
          const Text('The offer will be visible while it is active. The offer price must be lower than the product listing price.',style:TextStyle(fontSize:12,color:Colors.black54)),
        ])),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,{'product_id':selected,'title':title.text.trim(),'price':price.text.trim(),'days':days}),child:const Text('Publish offer')),
        ],
      ),
    ));
    title.dispose(); price.dispose();
    if (result == null) return;
    final product = _myProducts.firstWhere((p)=>p['id'].toString()==result['product_id']);
    final original = int.tryParse((product['price_amount'] ?? product['price_tzs'] ?? '').toString()) ?? 0;
    final offerPrice = int.tryParse(result['price'].toString().replaceAll(',','')) ?? 0;
    final headline = result['title'].toString();
    if (headline.length < 3 || offerPrice <= 0 || original <= 0 || offerPrice >= original) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter an offer headline and a valid price lower than the current listing price.')));
      return;
    }
    setState(()=>_saving=true);
    try {
      await _db.from('product_offers').insert({
        'product_id':result['product_id'],
        'seller_id':user.id,
        'title':headline,
        'offer_price_tzs':offerPrice,
        'original_price_tzs':original,
        'starts_at':DateTime.now().toUtc().toIso8601String(),
        'ends_at':DateTime.now().toUtc().add(Duration(days:result['days'] as int)).toIso8601String(),
      });
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your offer is now published.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Offer could not be published: $e')));
    } finally { if (mounted) setState(()=>_saving=false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('Offers & special deals'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
    floatingActionButton:Supabase.instance.client.auth.currentUser==null?null:FloatingActionButton.extended(
      onPressed:_saving?null:_createOffer,
      icon:_saving?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.local_offer_outlined),
      label:const Text('Create offer'),
    ),
    body:_loading?const Center(child:CircularProgressIndicator())
      :_error!=null?Center(child:Padding(padding:const EdgeInsets.all(20),child:Text(_error!)))
      :_offers.isEmpty?Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Icon(Icons.local_offer_outlined,size:56,color:Color(0xFFB3261E)),
        const SizedBox(height:12),
        const Text('No live offers yet',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),
        const SizedBox(height:6),
        const Text('Sellers can publish a time-limited special price for any active listing. New offers will appear here.',textAlign:TextAlign.center,style:TextStyle(color:Colors.black54)),
      ])))
      :ListView.separated(padding:const EdgeInsets.fromLTRB(14,14,14,90),itemCount:_offers.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(context,index){
        final row=_offers[index], product=row['products'] is Map?Map<String,dynamic>.from(row['products']):<String,dynamic>{};
        final images=product['image_urls'] as List? ?? const [];
        final image=images.isNotEmpty?images.first.toString():product['image_url']?.toString();
        final ends=DateTime.tryParse((row['ends_at']??'').toString())?.toLocal();
        return Card(clipBehavior:Clip.antiAlias,child:Row(children:[
          SizedBox(width:118,height:132,child:image==null||image.isEmpty?const ColoredBox(color:Color(0xFFFFF2C6),child:Icon(Icons.shopping_bag_outlined,size:38)):Image.network(image,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFFFFF2C6),child:Icon(Icons.image_not_supported_outlined)))),
          Expanded(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:const Color(0xFFFFE4A3),borderRadius:BorderRadius.circular(20)),child:const Text('SPECIAL OFFER',style:TextStyle(fontSize:10,fontWeight:FontWeight.w900,color:Color(0xFF9C241D)))),
            const SizedBox(height:7),
            Text(row['title'].toString(),style:const TextStyle(fontWeight:FontWeight.w900,fontSize:15),maxLines:2,overflow:TextOverflow.ellipsis),
            Text(product['name']?.toString()??'',style:const TextStyle(color:Colors.black54,fontSize:12)),
            const SizedBox(height:6),
            Row(children:[
              Text('TZS ${row['offer_price_tzs']}',style:const TextStyle(color:Color(0xFF137A45),fontWeight:FontWeight.w900,fontSize:16)),
              const SizedBox(width:8),
              Text('TZS ${row['original_price_tzs']}',style:const TextStyle(color:Colors.black45,decoration:TextDecoration.lineThrough,fontSize:12)),
            ]),
            Text('${product['location']??''} • Ends ${ends==null?'soon':ends.toString().substring(0,16)}',style:const TextStyle(fontSize:10,color:Colors.black54)),
          ]))),
        ]));
      }),
  );
}
