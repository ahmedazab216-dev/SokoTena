import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SellerRatingPage extends StatefulWidget {
  const SellerRatingPage({super.key, required this.productId, required this.productName, this.languageCode = 'en'});
  final String productId;
  final String productName;
  final String languageCode;
  @override
  State<SellerRatingPage> createState() => _SellerRatingPageState();
}

class _SellerRatingPageState extends State<SellerRatingPage> {
  final _db = Supabase.instance.client;
  final _review = TextEditingController();
  bool _loading = true, _saving = false;
  String? _sellerId, _error;
  List<Map<String,dynamic>> _eligibleOrders = [];
  int _stars = 5;

  String get _ratingLabel {
    const labels = <String, List<String>>{
      'en': ['Poor', 'Weak', 'Average', 'Very good', 'Excellent'],
      'sw': ['Mbaya sana', 'Dhaifu', 'Wastani', 'Nzuri sana', 'Bora kabisa'],
      'fr': ['Mauvais', 'Faible', 'Moyen', 'Très bien', 'Excellent'],
      'ar': ['سيئ', 'ضعيف', 'متوسط', 'جيد جداً', 'ممتاز'],
    };
    return (labels[widget.languageCode] ?? labels['en']!)[_stars - 1];
  }
  String? _selectedOrder;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final product = await _db.from('products').select('seller_id').eq('id', widget.productId).single();
      final seller = product['seller_id'].toString();
      final user = _db.auth.currentUser!.id;
      final orders = await _db.from('orders').select('id,order_number,order_items!inner(product_id,seller_id)')
        .eq('customer_id', user).eq('status','completed')
        .eq('order_items.product_id',widget.productId).eq('order_items.seller_id',seller);
      final ratings = await _db.from('seller_ratings').select('order_id')
        .eq('reviewer_id',user).eq('seller_id',seller);
      final rated = ratings.map((e)=>e['order_id'].toString()).toSet();
      if (!mounted) return;
      setState(() {
        _sellerId=seller;
        _eligibleOrders=List<Map<String,dynamic>>.from(orders).where((o)=>!rated.contains(o['id'].toString())).toList();
        _loading=false;
      });
    } catch (_) {
      if (mounted) setState(() { _error='Could not load your eligible purchases.'; _loading=false; });
    }
  }

  Future<void> _submit() async {
    if (_sellerId==null || _selectedOrder==null || _saving) return;
    setState(()=>_saving=true);
    try {
      await _db.from('seller_ratings').insert({
        'order_id':_selectedOrder,'product_id':widget.productId,
        'seller_id':_sellerId,'reviewer_id':_db.auth.currentUser!.id,
        'stars':_stars,'review_text':_review.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Thank you. Your verified seller rating was submitted.')));
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Rating could not be submitted. Only completed purchases can be rated.')));
    } finally { if (mounted) setState(()=>_saving=false); }
  }

  @override
  void dispose(){_review.dispose();super.dispose();}

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('Rate this seller')),
    body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Text(_error!)):
      _eligibleOrders.isEmpty?const Center(child:Padding(padding:EdgeInsets.all(24),child:Text('You can rate this seller after a completed purchase. Each completed order can be rated once.'))):
      ListView(padding:const EdgeInsets.all(20),children:[
        Text(widget.productName,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        const SizedBox(height:16),
        const Text('Your rating',style:TextStyle(fontWeight:FontWeight.w600)),
        Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(5,(i)=>IconButton(
          onPressed:()=>setState(()=>_stars=i+1),
          icon:Icon(i<_stars?Icons.star:Icons.star_border,color:Colors.amber,size:36)))),
        Center(child:Text('$_stars out of 5 stars')),
        Center(child:Text(
          _ratingLabel,
          style: const TextStyle(fontWeight: FontWeight.w600),
        )),
        const SizedBox(height:16),
        DropdownButtonFormField<String>(
          value:_selectedOrder,
          decoration:const InputDecoration(labelText:'Completed order'),
          items:_eligibleOrders.map((o)=>DropdownMenuItem<String>(value:o['id'].toString(),child:Text((o['order_number'] ?? o['id']).toString()))).toList(),
          onChanged:(v)=>setState(()=>_selectedOrder=v)),
        const SizedBox(height:12),
        TextField(controller:_review,maxLines:4,maxLength:1000,decoration:const InputDecoration(labelText:'Optional review',hintText:'Share your experience with this seller')),
        const SizedBox(height:16),
        FilledButton(onPressed:_saving||_selectedOrder==null?null:_submit,
          child:_saving?const CircularProgressIndicator():const Text('Submit rating')),
      ]),
  );
}
