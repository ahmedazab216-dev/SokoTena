import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'seller_order_details_page.dart';

/// Seller-facing listing and incoming-order manager. Product removal is a
/// reversible soft-hide so order history and audit references remain intact.
class MyListingsOrdersPage extends StatefulWidget {
  const MyListingsOrdersPage({super.key, this.languageCode = 'en'});
  final String languageCode;
  @override State<MyListingsOrdersPage> createState() => _MyListingsOrdersPageState();
}

class _MyListingsOrdersPageState extends State<MyListingsOrdersPage> with SingleTickerProviderStateMixin {
  final _db = Supabase.instance.client;
  late final TabController _tabs = TabController(length: 2, vsync: this);
  List<Map<String,dynamic>> _products = [];
  List<Map<String,dynamic>> _orders = [];
  bool _loadingProducts = true, _loadingOrders = true;
  String? _productError, _orderError;
  String get _uid => _db.auth.currentUser!.id;

  @override void initState() { super.initState(); _loadProducts(); _loadOrders(); }
  @override void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _loadProducts() async {
    try {
      final rows = await _db.from('products')
        .select('id,name,category,description,price_tzs,location,image_url,attributes,category_path,is_active,moderation_status,moderation_reason,created_at')
        .eq('seller_id', _uid).eq('country_code','TZ')
        .order('created_at', ascending:false);
      final products = List<Map<String,dynamic>>.from(rows);
      const stagingPrefix = 'sokolink-staging://';
      for (final product in products) {
        final storedUrl = (product['image_url'] ?? '').toString();
        if (!storedUrl.startsWith(stagingPrefix)) continue;
        final objectPath = storedUrl.substring(stagingPrefix.length);
        if (!objectPath.startsWith('$_uid/')) continue;
        try {
          final signed = await _db.storage
            .from('sokotena-product-staging')
            .createSignedUrl(objectPath, 3600);
          product['image_url'] = signed;
        } catch (error) {
          debugPrint('SokoLink could not sign the seller private listing photo: $error');
          product['image_url'] = null;
        }
      }
      if (!mounted) return;
      setState(() { _products = products; _loadingProducts=false; _productError=null; });
    } catch(e) { if(mounted) setState(() { _loadingProducts=false; _productError=e.toString(); }); }
  }

  Future<void> _loadOrders() async {
    try {
      final rows = await _db.from('order_items')
        .select('id,order_id,product_id,product_name,unit_price_tzs,quantity,line_total_tzs,fulfillment_status,orders!inner(id,order_number,customer_name,status,payment_status,created_at,delivery_address)')
        .eq('seller_id', _uid).order('id', ascending:false);
      if (!mounted) return;
      setState(() { _orders = List<Map<String,dynamic>>.from(rows); _loadingOrders=false; _orderError=null; });
    } catch(e) { if(mounted) setState(() { _loadingOrders=false; _orderError=e.toString(); }); }
  }

  Future<void> _edit(Map<String,dynamic> row) async {
    final name = TextEditingController(text:(row['name']??'').toString());
    final price = TextEditingController(text:(row['price_tzs']??'').toString());
    final description = TextEditingController(text:(row['description']??'').toString());
    final location = TextEditingController(text:(row['location']??'').toString());
    final attributes = Map<String,dynamic>.from(row['attributes'] as Map? ?? const <String,dynamic>{});
    final otherControllers = <String,TextEditingController>{
      for (final entry in attributes.entries.where((entry) => entry.key.endsWith('_other')))
        entry.key: TextEditingController(text:entry.value.toString()),
    };
    final ok = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Edit listing'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Title')),
        TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Price (TZS)')),
        TextField(controller:description,maxLines:3,decoration:const InputDecoration(labelText:'Description')),
        TextField(controller:location,decoration:const InputDecoration(labelText:'Location')),
        if (otherControllers.isNotEmpty) ...[
          const SizedBox(height:8),
          const Align(alignment:Alignment.centerLeft,child:Text('Custom Other values',style:TextStyle(fontWeight:FontWeight.w700))),
          ...otherControllers.entries.map((entry)=>Padding(
            padding:const EdgeInsets.only(top:6),
            child:TextField(
              controller:entry.value,
              decoration:InputDecoration(
                labelText:'${entry.key.replaceAll('_other','').replaceAll('_',' ')} — specify other',
              ),
            ),
          )),
        ],
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save changes'))],
    ));
    if(ok==true) {
      final amount=int.tryParse(price.text.replaceAll(',','').trim());
      if(name.text.trim().isEmpty || amount==null || amount<0) {
        _note('Enter a title and a valid price.'); 
      } else {
        try {
          for (final entry in otherControllers.entries) {
            final value = entry.value.text.trim();
            if (value.isEmpty) attributes.remove(entry.key);
            else attributes[entry.key] = value;
          }
          await _db.from('products').update({
            'name':name.text.trim(),'price_tzs':amount,'price_amount':amount,
            'description':description.text.trim(),'location':location.text.trim(),
            'attributes':attributes,
            'updated_at':DateTime.now().toUtc().toIso8601String(),
          }).eq('id',row['id']).eq('seller_id',_uid);
          try {
            final review=await _db.functions.invoke('sokolink-marketplace-ai',body:{
              'mode':'listing_moderate','product_id':row['id'].toString(),'language':widget.languageCode,
            });
            final reviewData=review.data is Map?Map<String,dynamic>.from(review.data as Map):<String,dynamic>{};
            _note(reviewData['approved']==true?'Listing updated and approved by AI.':'Listing updated but remains hidden: ${reviewData['reason']??reviewData['error']??'AI review is pending.'}');
          } catch(reviewError) {
            _note('Listing saved but remains hidden until AI review completes: $reviewError');
          }
          await _loadProducts();
        } catch(e) { _note('Could not update listing: $e'); }
      }
    }
    name.dispose();price.dispose();description.dispose();location.dispose();
    for (final controller in otherControllers.values) {
      controller.dispose();
    }
  }

  Future<void> _hide(Map<String,dynamic> row) async {
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Remove this listing?'),
      content:const Text('The listing will disappear from buyers, while order history is preserved. You can restore it later.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Keep listing')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Remove listing'))],
    ));
    if(ok!=true)return;
    try {
      await _db.from('products').update({'is_active':false,'updated_at':DateTime.now().toUtc().toIso8601String()})
        .eq('id',row['id']).eq('seller_id',_uid);
      await _loadProducts();_note('Listing removed from the marketplace.');
    } catch(e) { _note('Could not remove listing: $e'); }
  }

  Future<void> _deletePermanently(Map<String,dynamic> row) async {
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Delete listing permanently?'),
      content:const Text('If this listing is linked to an order, the app will preserve its order history and hide it instead.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))],
    ));
    if(ok!=true)return;
    try {
      await _db.from('products').delete().eq('id',row['id']).eq('seller_id',_uid);
      await _loadProducts();_note('Listing deleted.');
    } catch(e) {
      try {
        await _db.from('products').update({'is_active':false,'updated_at':DateTime.now().toUtc().toIso8601String()})
          .eq('id',row['id']).eq('seller_id',_uid);
        await _loadProducts();_note('Listing is linked to transaction history, so it was hidden instead of deleted.');
      } catch(fallbackError) { _note('Could not delete or hide listing: $fallbackError'); }
    }
  }

  Future<void> _restore(Map<String,dynamic> row) async {
    try {
      final profile = await _db.from('profiles').select('role').eq('id', _uid).maybeSingle();
      if (profile?['role'] == 'owner') {
        final result = await _db.functions.invoke('sokolink-listing-media', body: {
          'mode': 'owner_publish',
          'product_id': row['id'].toString(),
        });
        final data = result.data is Map ? Map<String, dynamic>.from(result.data as Map) : <String, dynamic>{};
        if (data['approved'] != true) {
          throw StateError((data['error'] ?? 'The listing could not be safely restored.').toString());
        }
      } else {
        await _db.from('products').update({'is_active':true,'updated_at':DateTime.now().toUtc().toIso8601String()})
          .eq('id',row['id']).eq('seller_id',_uid);
      }
      await _loadProducts();_note('Listing restored.');
    } catch(e) { _note('Could not restore listing: $e'); }
  }

  Future<void> _advanceOrder(Map<String,dynamic> row,String next) async {
    try {
      await _db.rpc('seller_update_marketplace_order_status',params:{
        'p_order_id':row['order_id'],'p_new_status':next,
      });
      await _loadOrders();_note('Order status updated.');
    } catch(e) { _note('Could not update order: $e'); }
  }

  void _note(String value) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(value))); }

  @override Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('My listings & orders'),bottom:TabBar(controller:_tabs,tabs:const[
      Tab(icon:Icon(Icons.inventory_2_outlined),text:'My listings'),
      Tab(icon:Icon(Icons.receipt_long_outlined),text:'Incoming orders'),
    ])),
    body:TabBarView(controller:_tabs,children:[
      RefreshIndicator(onRefresh:_loadProducts,child:_loadingProducts?const Center(child:CircularProgressIndicator()):_productError!=null
        ?ListView(children:[Padding(padding:const EdgeInsets.all(24),child:Text('Could not load your listings: $_productError'))])
        :_products.isEmpty?ListView(children:const[Padding(padding:EdgeInsets.all(28),child:Center(child:Text('You have not posted any listings yet.')))])
        :ListView.builder(itemCount:_products.length,itemBuilder:(ctx,i){
          final row=_products[i];final active=row['is_active']==true;
          return Card(margin:const EdgeInsets.symmetric(horizontal:12,vertical:6),child:ListTile(
            leading:(row['image_url']??'').toString().isEmpty?const CircleAvatar(child:Icon(Icons.inventory_2_outlined)):CircleAvatar(backgroundImage:NetworkImage(row['image_url'].toString())),
            title:Text((row['name']??'Listing').toString(),maxLines:2,overflow:TextOverflow.ellipsis),
            subtitle:Text('TZS ${row['price_tzs']??0} • ${(row['moderation_status']??'approved').toString()} • ${active?'Visible':'Not visible'}${(row['moderation_reason']??'').toString().isEmpty?'':'\n${row['moderation_reason']}'}'),
            isThreeLine:false,
            trailing:PopupMenuButton<String>(onSelected:(v){if(v=='edit')_edit(row);if(v=='remove')_hide(row);if(v=='delete')_deletePermanently(row);if(v=='restore')_restore(row);},itemBuilder:(_)=>[
              const PopupMenuItem(value:'edit',child:Text('Edit listing')),
              const PopupMenuItem(value:'delete',child:Text('Delete listing')),
              if(active)const PopupMenuItem(value:'remove',child:Text('Remove listing')),
              if(!active)const PopupMenuItem(value:'restore',child:Text('Restore listing')),
            ]),
          ));
        })),
      RefreshIndicator(onRefresh:_loadOrders,child:_loadingOrders?const Center(child:CircularProgressIndicator()):_orderError!=null
        ?ListView(children:[Padding(padding:const EdgeInsets.all(24),child:Text('Could not load incoming orders: $_orderError'))])
        :_orders.isEmpty?ListView(children:const[Padding(padding:EdgeInsets.all(28),child:Center(child:Text('No incoming orders yet.')))])
        :ListView.builder(itemCount:_orders.length,itemBuilder:(ctx,i){
          final row=_orders[i], order=Map<String,dynamic>.from(row['orders'] as Map? ?? {});
          final status=(order['status']??row['fulfillment_status']??'pending').toString();
          return Card(margin:const EdgeInsets.symmetric(horizontal:12,vertical:6),child:InkWell(
            borderRadius:BorderRadius.circular(12),
            onTap:() async {
              final changed=await Navigator.of(ctx).push<bool>(MaterialPageRoute<bool>(
                builder:(_)=>SellerOrderDetailsPage(row:row,order:order,languageCode:widget.languageCode),
              ));
              if(changed==true && mounted) await _loadOrders();
            },
            child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Order ${order['order_number']??row['order_id']}',style:const TextStyle(fontWeight:FontWeight.w800)),
            Text((row['product_name']??'Product').toString()),
            Text('Qty: ${row['quantity']??1} • TZS ${row['line_total_tzs']??0}'),
            Text('Buyer: ${order['customer_name']??'Customer'}'),
            Text('Status: $status • Payment: ${order['payment_status']??'unknown'}'),
            if(order['payment_status']=='paid' && !['cancelled','returned','refunded','completed'].contains(status))
              Wrap(spacing:8,children:[
                if(status=='confirmed')TextButton(onPressed:()=>_advanceOrder(row,'preparing'),child:const Text('Mark preparing')),
                if(status=='preparing')TextButton(onPressed:()=>_advanceOrder(row,'out_for_delivery'),child:const Text('Out for delivery')),
                if(status=='pending')TextButton(onPressed:()=>_advanceOrder(row,'confirmed'),child:const Text('Confirm order')),
              ]),
          ]))));
        })),
    ]),
  );
}
