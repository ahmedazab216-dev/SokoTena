import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OwnerMarketplaceControlPage extends StatefulWidget {
  const OwnerMarketplaceControlPage({super.key});
  @override State<OwnerMarketplaceControlPage> createState() => _OwnerMarketplaceControlPageState();
}

class _OwnerMarketplaceControlPageState extends State<OwnerMarketplaceControlPage>
    with SingleTickerProviderStateMixin {
  final db = Supabase.instance.client;
  late final TabController tabs;
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> shops = [];

  @override void initState() {
    super.initState();
    tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override void dispose() { tabs.dispose(); super.dispose(); }

  Future<List<Map<String, dynamic>>> _fetchAllRows(
    String table,
    String columns, {
    String orderBy = 'created_at',
  }) async {
    const pageSize = 500;
    final rows = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final page = await db.from(table).select(columns)
          .order(orderBy, ascending: orderBy != 'created_at')
          .range(offset, offset + pageSize - 1);
      final batch = List<Map<String, dynamic>>.from(page);
      rows.addAll(batch);
      if (batch.length < pageSize) break;
      offset += pageSize;
    }
    return rows;
  }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final user = db.auth.currentUser;
      if (user == null) throw Exception('Please sign in as the company Owner.');
      final profile = await db.from('profiles').select('role').eq('id', user.id).maybeSingle();
      final role = (profile?['role'] ?? '').toString();
      if (!['owner', 'admin'].contains(role)) {
        throw Exception('Owner or administrator access is required.');
      }

      final results = await Future.wait([
        _fetchAllRows(
          'products',
          'id,seller_id,name,category,description,price_tzs,price_amount,price_currency,location,image_url,image_urls,is_active,moderation_status,moderation_reason,moderation_reviewed_at,created_at,country_code',
        ),
        _fetchAllRows(
          'seller_business_profiles',
          'id,business_name,business_category,description,country_code,city,area,avatar_url,banner_url,gallery_urls,is_public,created_at',
        ),
        _fetchAllRows(
          'seller_shop_departments',
          'id,seller_id,name,is_active,sort_order',
          orderBy: 'sort_order',
        ),
        _fetchAllRows(
          'seller_shop_shelves',
          'id,seller_id,title,caption,image_url,price_notes,is_active,department_id,sort_order',
          orderBy: 'sort_order',
        ),
      ]);

      final productRows = results[0];
      final shopRows = results[1];
      final departmentsBySeller = <String, List<Map<String, dynamic>>>{};
      final shelvesBySeller = <String, List<Map<String, dynamic>>>{};
      for (final row in results[2]) {
        departmentsBySeller.putIfAbsent(row['seller_id'].toString(), () => []).add(row);
      }
      for (final row in results[3]) {
        shelvesBySeller.putIfAbsent(row['seller_id'].toString(), () => []).add(row);
      }
      final enriched = shopRows.map((shop) {
        final sellerId = shop['id'].toString();
        return <String, dynamic>{
          ...shop,
          'departments': departmentsBySeller[sellerId] ?? const <Map<String, dynamic>>[],
          'shelves': shelvesBySeller[sellerId] ?? const <Map<String, dynamic>>[],
        };
      }).toList();

      if (!mounted) return;
      setState(() {
        products = productRows;
        shops = enriched;
        loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  String _price(Map<String, dynamic> row) {
    final value = row['price_amount'] ?? row['price_tzs'] ?? 0;
    final currency = (row['price_currency'] ?? 'TZS').toString();
    return '$currency $value';
  }

  Future<void> _toggleProduct(Map<String, dynamic> product) async {
    try {
      await db.from('products').update({'is_active': !(product['is_active'] == true)}).eq('id', product['id']);
      await _load();
    } catch (e) { _message('Could not update listing: $e'); }
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Remove marketplace listing?'),
      content: Text(
        '“${product['name']}” will be removed from public listings. Its order, offer, chat, and points history will be preserved.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep listing')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Remove from marketplace'),
        ),
      ],
    ));
    if (yes != true) return;
    try {
      await db.from('products').update({
        'is_active': false,
        'moderation_status': 'rejected',
        'moderation_reason': 'Removed by owner',
        'moderation_reviewed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', product['id']);
      _message('Listing removed from public marketplace; transaction history preserved.');
      await _load();
    } catch (e) {
      _message('Could not remove listing: $e');
    }
  }

  Future<void> _toggleShop(Map<String, dynamic> shop) async {
    try {
      await db.from('seller_business_profiles').update({'is_public': !(shop['is_public'] == true)}).eq('id', shop['id']);
      await _load();
    } catch (e) { _message('Could not update shop visibility: $e'); }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Owner • Marketplace control'),
      actions: [IconButton(onPressed: loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh')],
      bottom: TabBar(controller: tabs, tabs: const [
        Tab(icon: Icon(Icons.inventory_2_outlined), text: 'All listings'),
        Tab(icon: Icon(Icons.storefront_outlined), text: 'All shops'),
      ]),
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : error != null
        ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline, size: 42),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Try again')),
            ],
          )))
        : TabBarView(controller: tabs, children: [
            _buildProducts(),
            _buildShops(),
          ]),
  );

  Widget _buildProducts() {
    if (products.isEmpty) return const Center(child: Text('No listings found.'));
    return RefreshIndicator(onRefresh: _load, child: ListView.builder(
      padding: const EdgeInsets.all(12), itemCount: products.length,
      itemBuilder: (context, index) {
        final p = products[index];
        final active = p['is_active'] == true;
        final imageList = p['image_urls'];
        final image = (p['image_url'] ?? (imageList is List && imageList.isNotEmpty ? imageList.first : '')).toString();
        return Card(child: Padding(padding: const EdgeInsets.all(10), child: Row(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: BorderRadius.circular(9), child: SizedBox(
              width: 82, height: 82,
              child: image.isEmpty
                ? const ColoredBox(color: Color(0xFFE9EEF2), child: Icon(Icons.image_outlined, size: 30))
                : Image.network(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined)),
            )),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((p['name'] ?? 'Untitled listing').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text('${p['category'] ?? ''} • ${p['location'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
              Text(_price(p), style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF168A35))),
              Text('Seller: ${p['seller_id']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Colors.black54)),
              Text('Status: ${active ? 'Published' : 'Hidden'} • ${p['moderation_status'] ?? 'not reviewed'}', style: const TextStyle(fontSize: 10)),
              Row(children: [
                TextButton.icon(onPressed: () => _toggleProduct(p), icon: Icon(active ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 17), label: Text(active ? 'Hide' : 'Publish')),
                TextButton.icon(onPressed: () => _deleteProduct(p), icon: const Icon(Icons.remove_circle_outline, size: 17, color: Colors.red), label: const Text('Remove', style: TextStyle(color: Colors.red))),
              ]),
            ])),
          ],
        )));
      },
    ));
  }

  Widget _buildShops() {
    if (shops.isEmpty) return const Center(child: Text('No seller shops found.'));
    return RefreshIndicator(onRefresh: _load, child: ListView.builder(
      padding: const EdgeInsets.all(12), itemCount: shops.length,
      itemBuilder: (context, index) {
        final shop = shops[index];
        final shelves = List<Map<String, dynamic>>.from(shop['shelves'] as List? ?? const []);
        final departments = List<Map<String, dynamic>>.from(shop['departments'] as List? ?? const []);
        final avatar = (shop['avatar_url'] ?? shop['banner_url'] ?? '').toString();
        return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(radius: 25, backgroundImage: avatar.isEmpty ? null : NetworkImage(avatar), child: avatar.isEmpty ? const Icon(Icons.storefront) : null),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((shop['business_name'] ?? 'Unnamed shop').toString(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                Text('${shop['business_category'] ?? ''} • ${shop['city'] ?? ''}, ${shop['area'] ?? ''}', style: const TextStyle(fontSize: 11)),
                Text('Seller ID: ${shop['id']}', style: const TextStyle(fontSize: 9, color: Colors.black54)),
              ])),
              IconButton(onPressed: () => _toggleShop(shop), tooltip: (shop['is_public'] == true) ? 'Hide shop' : 'Make shop public',
                icon: Icon(shop['is_public'] == true ? Icons.visibility_outlined : Icons.visibility_off_outlined)),
            ]),
            const Divider(),
            Text('Departments: ${departments.length} • Shop displays: ${shelves.length}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            if (departments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: departments.map((department) => Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text((department['name'] ?? '').toString()),
                  )).toList(),
                ),
              ),
            if (shelves.isEmpty) const Padding(padding: EdgeInsets.only(top: 6), child: Text('No shop displays or price notes yet.', style: TextStyle(fontSize: 11, color: Colors.black54))),
            ...shelves.map((shelf) {
              final notes = shelf['price_notes'];
              final priceText = notes is List ? notes.map((e) => e.toString()).join(' • ') : (notes ?? '').toString();
              return ListTile(
                dense: true, contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text((shelf['title'] ?? 'Shop shelf').toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                subtitle: Text('${shelf['caption'] ?? ''}${priceText.isEmpty ? '' : '\nPrices: $priceText'}', style: const TextStyle(fontSize: 10)),
                isThreeLine: priceText.isNotEmpty,
              );
            }),
          ],
        )));
      },
    ));
  }
}
