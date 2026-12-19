import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Public, read-only storefront for a seller. Products are fetched in pages;
/// there is no per-seller listing cap.
class SellerStorePage extends StatefulWidget {
  const SellerStorePage({
    super.key,
    required this.sellerId,
    required this.onOpenListing,
    this.languageCode = 'en',
  });

  final String sellerId;
  final ValueChanged<String> onOpenListing;
  final String languageCode;

  @override
  State<SellerStorePage> createState() => _SellerStorePageState();
}

class _SellerStorePageState extends State<SellerStorePage> {
  static const int _pageSize = 24;
  Map<String, dynamic>? _business;
  Map<String, dynamic>? _contacts;
  Map<String, dynamic>? _rating;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _shelves = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _notPublic = false;
  String? _error;

  String _t(String en, String sw, String fr, String ar) => switch (widget.languageCode) {
    'sw' => sw,
    'fr' => fr,
    'ar' => ar,
    _ => en,
  };

  @override
  void initState() {
    super.initState();
    _loadStore();
  }

  Future<void> _loadStore() async {
    try {
      final db = Supabase.instance.client;
      final business = await db
          .from('seller_business_profiles')
          .select('id,business_name,business_category,description,city,area,avatar_url,avatar_icon,banner_url,gallery_urls,is_public,created_at')
          .eq('id', widget.sellerId)
          .eq('is_public', true)
          .maybeSingle();
      if (business == null) {
        if (mounted) setState(() { _notPublic = true; _loading = false; });
        return;
      }
      final results = await Future.wait([
        db.from('seller_public_profiles').select('full_name').eq('id', widget.sellerId).maybeSingle(),
        db.from('seller_public_contacts').select('phone,whatsapp').eq('seller_id', widget.sellerId).eq('contact_visible', true).maybeSingle(),
        db.from('seller_rating_summary').select('average_stars,rating_count,verified_rating_summary,summary_rating_count').eq('seller_id', widget.sellerId).maybeSingle(),
        db.from('seller_shop_departments').select('id,name,description').eq('seller_id', widget.sellerId).eq('is_active', true).order('sort_order'),
        db.from('seller_shop_shelves').select('id,title,caption,image_url,price_notes').eq('seller_id', widget.sellerId).eq('is_active', true).order('sort_order'),
      ]);
      if (!mounted) return;
      setState(() {
        _business = Map<String, dynamic>.from(business);
        _contacts = results[1] == null ? null : Map<String, dynamic>.from(results[1] as Map);
        _rating = results[2] == null ? null : Map<String, dynamic>.from(results[2] as Map);
        _departments = List<Map<String,dynamic>>.from(results[3] as List);
        _shelves = List<Map<String,dynamic>>.from(results[4] as List);
      });
      await _loadProducts(reset: true);
    } catch (error) {
      if (mounted) setState(() { _error = error.toString(); _loading = false; });
    }
  }

  Future<void> _loadProducts({bool reset = false}) async {
    if (_loadingMore || (!_hasMore && !reset)) return;
    if (mounted) setState(() {
      if (reset) { _products = []; _hasMore = true; }
      _loadingMore = true;
    });
    try {
      final offset = reset ? 0 : _products.length;
      final rows = await Supabase.instance.client
          .from('products')
          .select('id,name,category,description,price_tzs,price_amount,location,image_url,image_urls,condition,created_at')
          .eq('seller_id', widget.sellerId)
          .eq('is_active', true)
          .eq('country_code', 'TZ')
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(offset, offset + _pageSize - 1);
      final page = rows.map((row) => Map<String, dynamic>.from(row)).toList();
      if (!mounted) return;
      setState(() {
        _products = reset ? page : [..._products, ...page];
        _hasMore = page.length == _pageSize;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (mounted) setState(() {
        _error = error.toString();
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final business = _business;
    final name = (business?['business_name'] ?? '').toString();
    final location = [business?['area'], business?['city']]
        .where((value) => value != null && value.toString().trim().isNotEmpty)
        .join(', ');
    final average = (_rating?['average_stars'] as num?)?.toDouble();
    final ratingCount = (_rating?['rating_count'] as num?)?.toInt() ?? 0;
    final ratingSummary = (_rating?['verified_rating_summary'] ?? '').toString().trim();
    final summaryRatingCount = (_rating?['summary_rating_count'] as num?)?.toInt() ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text(_t('Seller store', 'Duka la muuzaji', 'Boutique vendeur', 'متجر البائع'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _notPublic
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_t('This seller has not made a public store available.', 'Muuzaji huyu hajaweka duka lake wazi.', 'Ce vendeur n’a pas rendu sa boutique publique.', 'هذا البائع لم يفتح متجره للعامة.'), textAlign: TextAlign.center),
                ))
              : _error != null && business == null
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
                  : RefreshIndicator(
                      onRefresh: () async { _error = null; await _loadProducts(reset: true); },
                      child: CustomScrollView(slivers: [
                        if ((business?['banner_url'] ?? '').toString().isNotEmpty)
                          SliverToBoxAdapter(child: Padding(
                            padding: const EdgeInsets.fromLTRB(16,12,16,0),
                            child: ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(business!['banner_url'].toString(),height:140,width:double.infinity,fit:BoxFit.cover)),
                          )),
                        if ((business?['gallery_urls'] as List? ?? const []).isNotEmpty)
                          SliverToBoxAdapter(child:SizedBox(height:116,child:ListView(
                            padding:const EdgeInsets.symmetric(horizontal:16,vertical:8),
                            scrollDirection:Axis.horizontal,
                            children:(business!['gallery_urls'] as List).map((url)=>Padding(padding:const EdgeInsets.only(right:8),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.network(url.toString(),width:120,height:100,fit:BoxFit.cover)))).toList(),
                          ))),
                        SliverToBoxAdapter(child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Card(child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                CircleAvatar(
                                  radius: 34,
                                  backgroundImage: (business?['avatar_url'] ?? '').toString().isNotEmpty
                                      ? NetworkImage(business!['avatar_url'].toString())
                                      : null,
                                  child: (business?['avatar_url'] ?? '').toString().isEmpty
                                      ? const Icon(Icons.storefront, size: 32)
                                      : null,
                                ),
                                const SizedBox(width: 14),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(name.isEmpty ? 'SokoLink seller' : name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                                  if ((business?['business_category'] ?? '').toString().isNotEmpty)
                                    Text(business!['business_category'].toString()),
                                  if (location.isNotEmpty) Text(location, style: Theme.of(context).textTheme.bodySmall),
                                ])),
                              ]),
                              if ((business?['description'] ?? '').toString().isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Text(business!['description'].toString()),
                              ],
                              const SizedBox(height: 10),
                              Wrap(spacing: 8, runSpacing: 6, children: [
                                Chip(avatar: const Icon(Icons.inventory_2_outlined, size: 16), label: Text('${_products.length}${_hasMore ? '+' : ''} ${_t('items loaded', 'bidhaa zimepakiwa', 'articles chargés', 'منتجات محمّلة')}')),
                                if (average != null && ratingCount > 0)
                                  Chip(avatar: const Icon(Icons.star, size: 16, color: Colors.amber), label: Text('${average.toStringAsFixed(1)} / 5 · $ratingCount')),
                                if (_contacts != null && (_contacts!['phone'] ?? '').toString().isNotEmpty)
                                  Chip(avatar: const Icon(Icons.phone, size: 16), label: Text(_contacts!['phone'].toString())),
                                if (_contacts != null && (_contacts!['whatsapp'] ?? '').toString().isNotEmpty)
                                  Chip(avatar: const Icon(Icons.chat, size: 16), label: Text('WhatsApp: ${_contacts!['whatsapp']}')),
                              ]),
                              const SizedBox(height: 10),
                              if (ratingCount >= 5 && ratingSummary.isNotEmpty && summaryRatingCount == ratingCount)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF4F8F3),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(_t('Verified rating summary', 'Muhtasari wa ukadiriaji uliothibitishwa', 'Résumé des évaluations vérifiées', 'ملخص التقييمات الموثقة'),
                                        style: const TextStyle(fontWeight: FontWeight.w800)),
                                      const SizedBox(height: 4),
                                      Text(ratingSummary),
                                      Text(_t('Based on $summaryRatingCount completed-order ratings.', 'Kulingana na ukadiriaji $summaryRatingCount wa oda zilizokamilika.', 'Basé sur $summaryRatingCount évaluations de commandes terminées.', 'مبني على $summaryRatingCount تقييماً لطلبات مكتملة.'),
                                        style: const TextStyle(fontSize: 10, color: Colors.black54)),
                                    ],
                                  ),
                                )
                              else
                                Text(
                                  ratingCount == 0
                                    ? _t('No verified ratings yet.', 'Bado hakuna ukadiriaji uliothibitishwa.', 'Aucune évaluation vérifiée pour le moment.', 'لا توجد تقييمات موثقة بعد.')
                                    : _t('A summary will appear after 5 verified ratings. ($ratingCount/5)', 'Muhtasari utaonekana baada ya ukadiriaji 5 uliothibitishwa. ($ratingCount/5)', 'Un résumé apparaîtra après 5 évaluations vérifiées. ($ratingCount/5)', 'سيظهر الملخص بعد 5 تقييمات موثقة. ($ratingCount/5)'),
                                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                                ),
                            ]),
                          )),
                        )),
                        if (_departments.isNotEmpty)
                          SliverToBoxAdapter(child:Padding(
                            padding:const EdgeInsets.fromLTRB(14,4,14,10),
                            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                              Text(_t('Shop departments','Sehemu za duka','Rayons de la boutique','أقسام المتجر'),style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
                              const SizedBox(height:6),
                              Wrap(spacing:7,runSpacing:5,children:_departments.map((d)=>Chip(label:Text(d['name'].toString()),avatar:const Icon(Icons.category_outlined,size:16))).toList()),
                            ]),
                          )),
                        if (_shelves.isNotEmpty)
                          SliverToBoxAdapter(child:Padding(
                            padding:const EdgeInsets.fromLTRB(14,4,14,12),
                            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                              Text(_t('Shop shelves','Rafu za duka','Étagères de la boutique','أرفف المتجر'),style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
                              const SizedBox(height:8),
                              ..._shelves.map((shelf)=>Card(clipBehavior:Clip.antiAlias,child:InkWell(
                                onTap:()=>showDialog<void>(context:context,builder:(ctx)=>Dialog(child:InteractiveViewer(child:Image.network(shelf['image_url'].toString(),fit:BoxFit.contain)))),
                                child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                                  Image.network(shelf['image_url'].toString(),height:190,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox(height:100,child:Icon(Icons.broken_image_outlined))),
                                  Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                                    Text(shelf['title'].toString(),style:const TextStyle(fontWeight:FontWeight.w800)),
                                    if((shelf['caption']??'').toString().isNotEmpty)Text(shelf['caption'].toString()),
                                    if((shelf['price_notes'] as List? ?? const []).isNotEmpty)
                                      Padding(padding:const EdgeInsets.only(top:6),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                                        Text(_t('Prices / item labels','Bei za bidhaa','Prix / articles','الأسعار / المنتجات'),style:const TextStyle(fontWeight:FontWeight.w700)),
                                        ...((shelf['price_notes'] as List).map((v)=>Text('• ${v.toString()}'))),
                                      ])),
                                    const SizedBox(height:4),
                                    Text(_t('Tap photo to zoom','Gusa picha ili kukuza','Touchez la photo pour zoomer','اضغط على الصورة للتكبير'),style:Theme.of(context).textTheme.bodySmall),
                                  ])),
                                ]),
                              ))),
                            ]),
                          )),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          sliver: _products.isEmpty
                              ? SliverToBoxAdapter(child: Padding(
                                  padding: const EdgeInsets.all(28),
                                  child: Center(child: Text(_t('No active listings yet.', 'Bado hakuna matangazo yanayotumika.', 'Aucune annonce active pour le moment.', 'لا توجد إعلانات نشطة حالياً.'))),
                                ))
                              : SliverGrid(
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .72,
                                  ),
                                  delegate: SliverChildBuilderDelegate((context, index) {
                                    final item = _products[index];
                                    final images = item['image_urls'] as List? ?? const [];
                                    final image = images.isNotEmpty ? images.first.toString() : (item['image_url'] ?? '').toString();
                                    final price = item['price_amount'] ?? item['price_tzs'] ?? 0;
                                    return Card(clipBehavior: Clip.antiAlias, child: InkWell(
                                      onTap: () => widget.onOpenListing(item['id'].toString()),
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                        Expanded(child: image.isEmpty
                                            ? const ColoredBox(color: Color(0xFFECEFF1), child: Icon(Icons.image_not_supported_outlined, size: 38))
                                            : Image.network(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFECEFF1), child: Icon(Icons.broken_image_outlined, size: 38)))),
                                        Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text((item['name'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                                          const SizedBox(height: 4),
                                          Text('TZS ${price.toString()}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF16852A))),
                                          Text((item['location'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                                        ])),
                                      ]),
                                    ));
                                  }, childCount: _products.length),
                                ),
                        ),
                        if (_error != null)
                          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(12), child: Text(_error!, textAlign: TextAlign.center))),
                        if (_hasMore)
                          SliverToBoxAdapter(child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                            child: Center(child: FilledButton.tonal(
                              onPressed: _loadingMore ? null : () => _loadProducts(),
                              child: _loadingMore
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                  : Text(_t('Load more products', 'Pakia bidhaa zaidi', 'Charger plus de produits', 'تحميل المزيد من المنتجات')),
                            )),
                          )),
                      ]),
                    ),
    );
  }
}
