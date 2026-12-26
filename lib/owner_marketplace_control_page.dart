import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OwnerMarketplaceControlPage extends StatefulWidget {
  final VoidCallback? onHomePreview;
  const OwnerMarketplaceControlPage({super.key, this.onHomePreview});
  @override State<OwnerMarketplaceControlPage> createState() => _OwnerMarketplaceControlPageState();
}

class _OwnerMarketplaceControlPageState extends State<OwnerMarketplaceControlPage>
    with SingleTickerProviderStateMixin {
  final db = Supabase.instance.client;
  late final TabController tabs;
  bool loading = true;
  bool _isOwner = false;
  String? error;
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> shops = [];
  List<Map<String, dynamic>> orders = [];
  List<Map<String, dynamic>> reports = [];
  List<Map<String, dynamic>> sellerApplications = [];
  String _listingQuery = '';
  String _listingStatus = 'all';
  String _listingCategory = 'all';

  @override void initState() {
    super.initState();
    tabs = TabController(length: 6, vsync: this);
    _load();
  }

  @override void dispose() { tabs.dispose(); super.dispose(); }

  static const int _pageSize = 100;
  final Map<String, int> _offsets = {};
  final Map<String, bool> _hasMore = {};
  final Set<String> _loadingMore = {};

  Future<List<Map<String, dynamic>>> _fetchPage(
    String table,
    String columns, {
    String orderBy = 'created_at',
    int offset = 0,
  }) async {
    final page = await db.from(table).select(columns)
        .order(orderBy, ascending: orderBy != 'created_at')
        .range(offset, offset + _pageSize - 1);
    final rows = List<Map<String, dynamic>>.from(page);
    _offsets[table] = offset + rows.length;
    _hasMore[table] = rows.length == _pageSize;
    return rows;
  }


  Future<Map<String, Map<String, dynamic>>> _loadShopRelated(List<String> sellerIds) async {
    final result = <String, Map<String, dynamic>>{};
    for (var start = 0; start < sellerIds.length; start += 10) {
      final batch = sellerIds.skip(start).take(10).toList();
      final rows = await Future.wait(batch.map((sellerId) async {
        final related = await Future.wait([
          db.from('seller_shop_departments')
              .select('id,seller_id,name,is_active,sort_order')
              .eq('seller_id', sellerId).order('sort_order').range(0, 999),
          db.from('seller_shop_shelves')
              .select('id,seller_id,title,caption,image_url,price_notes,is_active,department_id,sort_order')
              .eq('seller_id', sellerId).order('sort_order').range(0, 999),
          db.from('products')
              .select('id,seller_id,name,category,price_tzs,price_amount,price_currency,is_active,moderation_status,image_url,image_urls,created_at')
              .eq('seller_id', sellerId).order('created_at', ascending: false).range(0, 2000),
        ]);
        final productRows = List<Map<String, dynamic>>.from(related[2]);
        final truncated = productRows.length > 2000;
        return MapEntry(sellerId, <String, dynamic>{
          'departments': List<Map<String, dynamic>>.from(related[0]),
          'shelves': List<Map<String, dynamic>>.from(related[1]),
          'products': productRows.take(2000).toList(),
          'products_truncated': truncated,
        });
      }));
      for (final row in rows) {
        result[row.key] = row.value;
      }
    }
    return result;
  }

  Future<void> _loadMore(String table) async {
    if (loading || _hasMore[table] != true || !_loadingMore.add(table)) return;
    final columns = <String, String>{
      'products': 'id,seller_id,name,category,description,price_tzs,price_amount,price_currency,location,image_url,image_urls,is_active,moderation_status,moderation_reason,moderation_reviewed_at,created_at,country_code',
      'seller_business_profiles': 'id,business_name,business_category,description,country_code,city,area,avatar_url,banner_url,gallery_urls,is_public,archived_at,created_at',
      'orders': 'id,order_number,customer_id,customer_name,customer_phone,status,payment_method,payment_status,subtotal_tzs,delivery_fee_tzs,total_tzs,created_at,payment_reference',
      'marketplace_reports': 'id,reporter_id,target_type,product_id,reported_user_id,reason,details,status,admin_reply,created_at,reviewed_at',
      'seller_applications': 'id,user_id,business_name,contact_phone,location,status,admin_note,created_at,reviewed_at',
    };
    final select = columns[table];
    if (select == null) {
      _loadingMore.remove(table);
      return;
    }
    final previousOffset = _offsets[table] ?? 0;
    final previousHasMore = _hasMore[table] ?? false;
    try {
      final next = await _fetchPage(table, select, offset: previousOffset);
      if (!mounted) return;
      if (table == 'seller_business_profiles' && next.isNotEmpty) {
        final relatedBySeller = await _loadShopRelated(next.map((shop) => shop['id'].toString()).toList());
        for (final shop in next) {
          final related = relatedBySeller[shop['id'].toString()] ?? const <String, dynamic>{};
          shop.addAll(related);
        }
      }
      if (!mounted) return;
      setState(() {
        switch (table) {
          case 'products': products.addAll(next); break;
          case 'seller_business_profiles': shops.addAll(next); break;
          case 'orders': orders.addAll(next); break;
          case 'marketplace_reports': reports.addAll(next); break;
          case 'seller_applications': sellerApplications.addAll(next); break;
        }
      });
    } catch (e) {
      // Do not skip a page if loading a shop's related departments/shelves fails.
      _offsets[table] = previousOffset;
      _hasMore[table] = previousHasMore;
      _message('Could not load more $table: $e');
    } finally {
      _loadingMore.remove(table);
      if (mounted) setState(() {});
    }
  }

  Widget _loadMoreTile(String table) => Padding(
    padding: const EdgeInsets.all(16),
    child: Center(child: OutlinedButton(
      onPressed: _hasMore[table] == true && !_loadingMore.contains(table) ? () => _loadMore(table) : null,
      child: Text(_loadingMore.contains(table) ? 'Loading…' : (_hasMore[table] == true ? 'Load more' : 'End of records')),
    )),
  );

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final user = db.auth.currentUser;
      if (user == null) throw Exception('Please sign in as the company Owner.');
      final profile = await db.from('profiles').select('role').eq('id', user.id).maybeSingle();
      final role = (profile?['role'] ?? '').toString();
      _isOwner = role == 'owner';
      if (!['owner', 'admin'].contains(role)) {
        throw Exception('Owner or administrator access is required.');
      }

      _offsets.clear();
      _hasMore.clear();
      final results = await Future.wait([
        _fetchPage(
          'products',
          'id,seller_id,name,category,description,price_tzs,price_amount,price_currency,location,image_url,image_urls,is_active,moderation_status,moderation_reason,moderation_reviewed_at,created_at,country_code',
        ),
        _fetchPage(
          'seller_business_profiles',
          'id,business_name,business_category,description,country_code,city,area,avatar_url,banner_url,gallery_urls,is_public,archived_at,created_at',
        ),
        _fetchPage('orders', 'id,order_number,customer_id,customer_name,customer_phone,status,payment_method,payment_status,subtotal_tzs,delivery_fee_tzs,total_tzs,created_at,payment_reference'),
        _fetchPage('marketplace_reports', 'id,reporter_id,target_type,product_id,reported_user_id,reason,details,status,admin_reply,created_at,reviewed_at'),
        _fetchPage('seller_applications', 'id,user_id,business_name,contact_phone,location,status,admin_note,created_at,reviewed_at'),
      ]);

      final productRows = results[0];
      final shopRows = results[1];
      final relatedBySeller = await _loadShopRelated(shopRows.map((shop) => shop['id'].toString()).toList());
      final enriched = shopRows.map((shop) {
        final sellerId = shop['id'].toString();
        return <String, dynamic>{
          ...shop,
          ...?relatedBySeller[sellerId],
        };
      }).toList();

      if (!mounted) return;
      setState(() {
        products = productRows;
        shops = enriched;
        orders = List<Map<String, dynamic>>.from(results[2]);
        reports = List<Map<String, dynamic>>.from(results[3]);
        sellerApplications = List<Map<String, dynamic>>.from(results[4]);
        loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }


  Widget _metric(String title, String value, IconData icon) => Card(child: ListTile(
    leading: Icon(icon, color: const Color(0xFF0B5D1E)), title: Text(title, style: const TextStyle(fontSize: 11)),
    subtitle: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))));

  Widget _buildOverview() {
    final active = products.where((p) => p['is_active'] == true && p['moderation_status'] == 'approved').length;
    final pending = products.where((p) => (p['moderation_status'] ?? 'pending') == 'pending').length;
    final publicShops = shops.where((s) => s['is_public'] == true).length;
    final payments = orders.where((o) => o['payment_status'] == 'pending_review').length;
    final openReports = reports.where((r) => !['resolved', 'dismissed'].contains(r['status'])).length;
    final pendingSellers = sellerApplications.where((a) => a['status'] == 'pending').length;
    final gross = orders.fold<int>(0, (sum, o) => sum + ((o['total_tzs'] as num?)?.toInt() ?? 0));
    return RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(14), children: [
      const Text('SokoLink market pulse', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
      const Text('Loaded-page snapshot only. Use Load more in each list to inspect older records.', style: TextStyle(fontSize: 12, color: Colors.black54)),
      const SizedBox(height: 10),
      GridView.count(crossAxisCount: MediaQuery.of(context).size.width > 650 ? 3 : 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: 2.0, children: [
        _metric('Loaded approved listings', '${active}', Icons.inventory_2_outlined),
        _metric('Loaded public shops', '${publicShops}', Icons.storefront_outlined),
        _metric('Pending moderation', '${pending}', Icons.pending_actions_outlined),
        _metric('Loaded orders', '${orders.length}', Icons.shopping_bag_outlined),
        _metric('Payments awaiting review', '${payments}', Icons.payments_outlined),
        _metric('Open safety reports', '${openReports}', Icons.report_problem_outlined),
        _metric('Pending seller applications', '${pendingSellers}', Icons.how_to_reg_outlined),
        _metric('Loaded gross order value', 'TZS ${gross}', Icons.trending_up_outlined),
      ]),
      const SizedBox(height: 12),
      const Text('Needs attention', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
      _attention('Listing moderation', '${pending} listings waiting', Icons.fact_check_outlined, 1),
      _attention('Payment review', '${payments} payments waiting', Icons.receipt_long_outlined, 3),
      _attention('Marketplace safety', '${openReports} reports open', Icons.shield_outlined, 4),
      _attention('Seller onboarding', '${pendingSellers} applications pending', Icons.store_mall_directory_outlined, 5),
      const SizedBox(height: 8),
      const Text('Figures count only records loaded so far, not marketplace-wide totals. Gross order value is not confirmed collected money; payment references are manually reviewed and not gateway-verified.', style: TextStyle(fontSize: 11, color: Colors.black54)),
    ]));
  }

  Widget _attention(String title, String subtitle, IconData icon, int tab) => Card(child: ListTile(
    leading: Icon(icon, color: const Color(0xFF0B5D1E)), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: () => tabs.animateTo(tab)));

  Widget _buildOrders() {
    if (orders.isEmpty) return const Center(child: Text('No orders are visible to this account.'));
    return RefreshIndicator(onRefresh: _load, child: ListView.separated(padding: const EdgeInsets.all(12), itemCount: orders.length + (_hasMore['orders'] == true ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 6), itemBuilder: (context, i) {
        if (i == orders.length) return _loadMoreTile('orders');
        final o = orders[i]; final total = (o['total_tzs'] as num?)?.toInt() ?? 0;
        return Card(child: ListTile(leading: const Icon(Icons.receipt_long_outlined),
          title: Text((o['order_number'] ?? o['id']).toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('${o['customer_name'] ?? 'Customer'} • ${o['status'] ?? '—'}\\n${o['payment_method'] ?? '—'} • ${o['payment_status'] ?? '—'}\\n${o['created_at'] ?? ''}'),
          isThreeLine: true, trailing: Text('TZS ${total}', style: const TextStyle(fontWeight: FontWeight.w900))));
      }));
  }

  Widget _buildReports() {
    if (reports.isEmpty) return const Center(child: Text('No marketplace reports are visible.'));
    return RefreshIndicator(onRefresh: _load, child: ListView.separated(padding: const EdgeInsets.all(12), itemCount: reports.length + (_hasMore['marketplace_reports'] == true ? 1 : 0),
      separatorBuilder: (_, __) => const Divider(), itemBuilder: (context, i) {
        if (i == reports.length) return _loadMoreTile('marketplace_reports');
        final r = reports[i];
        return ListTile(leading: const Icon(Icons.flag_outlined, color: Colors.deepOrange),
          title: Text("${r['reason'] ?? 'Report'} • ${r['status'] ?? 'received'}", style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text("${r['target_type'] ?? ''} • ${r['details'] ?? ''}\\n${r['created_at'] ?? ''}"), isThreeLine: true);
      }));
  }

  Widget _buildSellers() {
    if (sellerApplications.isEmpty) return const Center(child: Text('No seller applications are visible.'));
    return RefreshIndicator(onRefresh: _load, child: ListView.separated(padding: const EdgeInsets.all(12), itemCount: sellerApplications.length + (_hasMore['seller_applications'] == true ? 1 : 0),
      separatorBuilder: (_, __) => const Divider(), itemBuilder: (context, i) {
        if (i == sellerApplications.length) return _loadMoreTile('seller_applications');
        final a = sellerApplications[i];
        return ListTile(leading: const Icon(Icons.storefront_outlined),
          title: Text((a['business_name'] ?? 'Seller application').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text("${a['location'] ?? ''} • ${a['contact_phone'] ?? ''}\\nStatus: ${a['status'] ?? '—'} • ${a['created_at'] ?? ''}"), isThreeLine: true,
          trailing: Text((a['status'] ?? '').toString().toUpperCase(), style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900)));
      }));
  }

  String _price(Map<String, dynamic> row) {
    final value = row['price_amount'] ?? row['price_tzs'] ?? 0;
    final currency = (row['price_currency'] ?? 'TZS').toString();
    return '$currency $value';
  }

  Future<void> _toggleProduct(Map<String, dynamic> product) async {
    final currentlyActive = product['is_active'] == true;
    if (!currentlyActive && !_isOwner) {
      _message('Only the company owner can override AI moderation and publish a pending listing.');
      return;
    }
    try {
      if (currentlyActive) {
        await db.from('products').update({'is_active': false}).eq('id', product['id']);
      } else {
        final result = await db.functions.invoke('sokolink-listing-media', body: {
          'mode': 'owner_publish',
          'product_id': product['id'].toString(),
        });
        final data = result.data is Map
            ? Map<String, dynamic>.from(result.data as Map)
            : <String, dynamic>{};
        if (data['approved'] != true) {
          throw StateError((data['error'] ?? 'The listing could not be safely published.').toString());
        }
      }
      _message(currentlyActive ? 'Listing hidden from buyers.' : 'Owner approved, media published and listing is now visible.');
      await _load();
    } catch (e) { _message('Could not update listing: $e'); }
  }

  Future<void> _rejectProduct(Map<String, dynamic> product) async {
    if (!_isOwner) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject this listing?'),
        content: Text('“${product['name']}” will remain in the seller\'s account but stay hidden from buyers.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reject listing')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await db.from('products').update({
        'is_active': false,
        'moderation_status': 'rejected',
        'moderation_reason': 'Rejected by SokoLink owner after manual review.',
        'moderation_reviewed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', product['id']);
      _message('Listing rejected and kept in the seller account.');
      await _load();
    } catch (e) {
      _message('Could not reject listing: $e');
    }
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
      // Soft-hide only: keep the listing row and all historical order references.
      await db.from('products').update({'is_active': false}).eq('id', product['id']);
      _message('Listing removed from public marketplace; transaction history preserved.');
      await _load();
    } catch (e) {
      _message('Could not remove listing: $e');
    }
  }

  Future<void> _editProductPrice(Map<String, dynamic> product) async {
    final controller = TextEditingController(text: (product['price_amount'] ?? product['price_tzs'] ?? 0).toString());
    final formKey = GlobalKey<FormState>();
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit price • ${product['name'] ?? 'Listing'}'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Price (TZS)', prefixText: 'TZS ', helperText: 'Enter a whole number greater than zero.'),
            validator: (raw) {
              final parsed = int.tryParse((raw ?? '').trim());
              if (parsed == null || parsed <= 0) return 'Enter a valid positive TZS price.';
              if (parsed > 9000000000000000) return 'Price is too large.';
              return null;
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            if (formKey.currentState?.validate() != true) return;
            Navigator.pop(ctx, int.parse(controller.text.trim()));
          }, child: const Text('Save price')),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    if (!_isOwner) {
      _message('Only the company owner can change marketplace listing prices from this control panel.');
      return;
    }
    try {
      await db.from('products').update({'price_tzs': value, 'price_amount': value, 'price_currency': 'TZS'}).eq('id', product['id']);
      _message('Price updated.');
      await _load();
    } catch (e) { _message('Could not update price: $e'); }
  }

  Future<void> _archiveShop(Map<String, dynamic> shop) async {
    final archived = shop['archived_at'] != null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(archived ? 'Restore shop record?' : 'Archive this shop?'),
        content: Text(archived
          ? 'The shop record will be restored but remain hidden. You can make it public separately.'
          : 'The shop will be hidden from public discovery and marked archived. Products, orders, offers, chats, and seller history will be preserved. This can be reversed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(archived ? 'Restore record' : 'Archive shop')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await db.from('seller_business_profiles').update({
        'archived_at': archived ? null : DateTime.now().toUtc().toIso8601String(),
        'is_public': false,
      }).eq('id', shop['id']);
      _message(archived ? 'Shop record restored and remains hidden.' : 'Shop archived; transaction history preserved.');
      await _load();
    } catch (e) { _message('Could not change shop archive state: $e'); }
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
      actions: [
        IconButton(onPressed: () { Navigator.of(context).pop(); widget.onHomePreview?.call(); }, icon: const Icon(Icons.home_outlined), tooltip: 'Preview customer Home'),
        IconButton(onPressed: loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
      ],
      bottom: TabBar(isScrollable: true, controller: tabs, tabs: const [
        Tab(icon: Icon(Icons.dashboard_outlined), text: 'Market overview'),
        Tab(icon: Icon(Icons.inventory_2_outlined), text: 'All listings'),
        Tab(icon: Icon(Icons.storefront_outlined), text: 'All shops'),
        Tab(icon: Icon(Icons.receipt_long_outlined), text: 'Orders & payments'),
        Tab(icon: Icon(Icons.flag_outlined), text: 'Reports'),
        Tab(icon: Icon(Icons.groups_outlined), text: 'Sellers'),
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
            _buildOverview(), _buildProducts(), _buildShops(), _buildOrders(), _buildReports(), _buildSellers(),
          ]),
  );

  Widget _buildProducts() {
    final categories = products
        .map((p) => (p['category'] ?? '').toString())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final query = _listingQuery.trim().toLowerCase();
    final filtered = products.where((product) {
      final status = (product['moderation_status'] ?? 'not reviewed')
          .toString()
          .toLowerCase();
      final isPublished =
          product['is_active'] == true && status == 'approved';
      final statusMatch = _listingStatus == 'all' ||
          (_listingStatus == 'published' && isPublished) ||
          (_listingStatus == 'pending' && status == 'pending') ||
          (_listingStatus == 'rejected' && status == 'rejected') ||
          (_listingStatus == 'hidden' && product['is_active'] != true);
      final category = (product['category'] ?? '').toString();
      final searchable = [
        product['name'],
        product['description'],
        product['location'],
        product['seller_id'],
        category,
      ].whereType<Object>().join(' ').toLowerCase();
      return statusMatch &&
          (_listingCategory == 'all' || category == _listingCategory) &&
          (query.isEmpty || searchable.contains(query));
    }).toList();

    final listingsView = RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: (filtered.isEmpty ? 1 : filtered.length) + (_hasMore['products'] == true ? 1 : 0),
              itemBuilder: (context, index) {
                if (filtered.isEmpty && index == 0) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No loaded listings match these filters. Load more to search older listings.')),
                  );
                }
                if (index == (filtered.isEmpty ? 1 : filtered.length)) return _loadMoreTile('products');
                final product = filtered[index];
                final active = product['is_active'] == true;
                final imageList = product['image_urls'];
                final image = (product['image_url'] ??
                        (imageList is List && imageList.isNotEmpty
                            ? imageList.first
                            : ''))
                    .toString();
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: SizedBox(
                            width: 82,
                            height: 82,
                            child: image.isEmpty
                                ? const ColoredBox(
                                    color: Color(0xFFE9EEF2),
                                    child: Icon(Icons.image_outlined, size: 30),
                                  )
                                : Image.network(
                                    image,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        const Icon(Icons.broken_image_outlined),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (product['name'] ?? 'Untitled listing').toString(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${product['category'] ?? ''} • ${product['location'] ?? ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              Text(
                                _price(product),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF168A35),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: () => _editProductPrice(product),
                                  icon: const Icon(Icons.edit_outlined, size: 16),
                                  label: const Text('Edit price'),
                                ),
                              ),
                              Text(
                                'Seller: ${product['seller_id']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 9,
                                  color: Colors.black54,
                                ),
                              ),
                              Text(
                                'Status: ${active ? 'Published' : 'Hidden'} • ${product['moderation_status'] ?? 'not reviewed'}',
                                style: const TextStyle(fontSize: 10),
                              ),
                              Row(
                                children: [
                                  TextButton.icon(
                                    onPressed: () => _toggleProduct(product),
                                    icon: Icon(
                                      active
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      size: 17,
                                    ),
                                    label: Text(active ? 'Hide' : 'Publish'),
                                  ),
                                  if (_isOwner && (product['moderation_status'] == 'pending' || product['moderation_status'] == 'needs_review'))
                                    TextButton.icon(
                                      onPressed: () => _rejectProduct(product),
                                      icon: const Icon(Icons.block_outlined, size: 17),
                                      label: const Text('Reject'),
                                    ),
                                  TextButton.icon(
                                    onPressed: () => _deleteProduct(product),
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                      size: 17,
                                      color: Colors.red,
                                    ),
                                    label: const Text(
                                      'Remove',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search title, seller, category or location',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (value) => setState(() => _listingQuery = value),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _listingStatus,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'all',
                          child: Text('All statuses'),
                        ),
                        DropdownMenuItem(
                          value: 'published',
                          child: Text('Published'),
                        ),
                        DropdownMenuItem(
                          value: 'pending',
                          child: Text('Pending'),
                        ),
                        DropdownMenuItem(
                          value: 'rejected',
                          child: Text('Rejected'),
                        ),
                        DropdownMenuItem(
                          value: 'hidden',
                          child: Text('Hidden'),
                        ),
                      ],
                      onChanged: (value) => setState(
                        () => _listingStatus = value ?? 'all',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _listingCategory,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: 'all',
                          child: Text('All categories'),
                        ),
                        ...categories.map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(
                              value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) => setState(
                        () => _listingCategory = value ?? 'all',
                      ),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    '${filtered.length} of ${products.length} loaded listings',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: listingsView),
      ],
    );
  }

  Widget _buildShops() {
    if (shops.isEmpty) return const Center(child: Text('No seller shops found.'));
    return RefreshIndicator(onRefresh: _load, child: ListView.builder(
      padding: const EdgeInsets.all(12), itemCount: shops.length + (_hasMore['seller_business_profiles'] == true ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == shops.length) return _loadMoreTile('seller_business_profiles');
        final shop = shops[index];
        final shelves = List<Map<String, dynamic>>.from(shop['shelves'] as List? ?? const []);
        final departments = List<Map<String, dynamic>>.from(shop['departments'] as List? ?? const []);
        final avatar = (shop['avatar_url'] ?? shop['banner_url'] ?? '').toString();
        final shopProducts = List<Map<String, dynamic>>.from(shop['products'] as List? ?? const []);
        final shopProductsTruncated = shop['products_truncated'] == true;
        final isArchived = shop['archived_at'] != null;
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
              IconButton(onPressed: isArchived ? null : () => _toggleShop(shop), tooltip: (shop['is_public'] == true) ? 'Hide shop' : 'Make shop public',
                icon: Icon(shop['is_public'] == true ? Icons.visibility_outlined : Icons.visibility_off_outlined)),
              IconButton(onPressed: () => _archiveShop(shop), tooltip: isArchived ? 'Restore archived shop' : 'Archive shop',
                icon: Icon(isArchived ? Icons.unarchive_outlined : Icons.archive_outlined)),
            ]),
            const Divider(),
            if (isArchived) const Chip(avatar: Icon(Icons.archive_outlined, size: 16), label: Text('Archived • hidden from public discovery')),
            Text('Loaded products: ${shopProducts.length} • Departments: ${departments.length} • Shop displays: ${shelves.length}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            if (shopProductsTruncated)
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text('Showing the newest 2,000 products for this shop. More listings exist; use the Products tab to browse the complete paginated listing.', style: TextStyle(fontSize: 11, color: Colors.deepOrange)),
              ),
            if (shopProducts.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 6), child: Text('No products from this shop are in the currently loaded listing pages.', style: TextStyle(fontSize: 11, color: Colors.black54))),
            ...shopProducts.map((product) => ListTile(
              dense: true, contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text((product['name'] ?? 'Untitled listing').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${_price(product)} • ${product['is_active'] == true ? 'Active' : 'Hidden'}'),
              trailing: IconButton(tooltip: 'Edit product price', onPressed: () => _editProductPrice(product), icon: const Icon(Icons.edit_outlined)),
            )),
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
