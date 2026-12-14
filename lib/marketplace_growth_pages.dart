import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'product_chat_page.dart';

class SavedSearchesPage extends StatefulWidget {
  const SavedSearchesPage({super.key});
  @override
  State<SavedSearchesPage> createState() => _SavedSearchesPageState();
}
class _SavedSearchesPageState extends State<SavedSearchesPage> {
  final _db = Supabase.instance.client;
  bool _loading = true;
  String? _error;
  List<Map<String,dynamic>> _rows = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final user = _db.auth.currentUser;
      if (user == null) throw StateError('Sign in to view saved searches.');
      final rows = await _db.from('saved_searches').select().eq('user_id', user.id).order('created_at', ascending: false);
      if (!mounted) return;
      setState(() { _rows = List<Map<String,dynamic>>.from(rows); _loading = false; });
    } catch (e) { if (mounted) setState(() { _error = e.toString(); _loading = false; }); }
  }
  Future<void> _delete(String id) async {
    try {
      await _db.from('saved_searches').delete().eq('id', id).eq('user_id', _db.auth.currentUser!.id);
      if (mounted) setState(() => _rows.removeWhere((row) => row['id'].toString() == id));
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not delete this saved search.'))); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved searches')),
    body: _loading ? const Center(child: CircularProgressIndicator())
      : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
      : _rows.isEmpty ? const Center(child: Text('No saved searches yet. Save a search from the marketplace to receive matching-product alerts.'))
      : ListView.separated(
        padding: const EdgeInsets.all(16), itemCount: _rows.length,
        separatorBuilder: (_,__) => const Divider(),
        itemBuilder: (context, index) {
          final row = _rows[index];
          final parts = <String>[
            if ((row['query_text'] ?? '').toString().trim().isNotEmpty) '"${row['query_text']}"',
            if ((row['category'] ?? '').toString().trim().isNotEmpty) row['category'].toString(),
            if ((row['location'] ?? '').toString().trim().isNotEmpty) row['location'].toString(),
            if (row['max_price_tzs'] != null) 'Up to TZS ${row['max_price_tzs']}',
          ];
          return ListTile(
            leading: const CircleAvatar(child: Icon(Icons.notifications_active_outlined)),
            title: Text(parts.join(' • '), maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: const Text('Alerts when a matching item is published'),
            trailing: IconButton(tooltip: 'Delete saved search', onPressed: () => _delete(row['id'].toString()), icon: const Icon(Icons.delete_outline, color: Colors.red)),
          );
        },
      ),
  );
}

class SellerAnalyticsPage extends StatefulWidget {
  const SellerAnalyticsPage({super.key});
  @override
  State<SellerAnalyticsPage> createState() => _SellerAnalyticsPageState();
}
class _SellerAnalyticsPageState extends State<SellerAnalyticsPage> {
  final _db = Supabase.instance.client;
  bool _loading = true;
  String? _error;
  int _active = 0, _sold = 0, _views = 0, _messages = 0, _featured = 0, _featuredViews = 0;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final user = _db.auth.currentUser;
      if (user == null) throw StateError('Sign in to view seller analytics.');
      final products = await _db.from('products').select('id,is_active,featured_until').eq('seller_id', user.id);
      final productRows = List<Map<String,dynamic>>.from(products);
      final ids = productRows.map((p) => p['id'].toString()).toSet();
      final active = productRows.where((p) => p['is_active'] == true).length;
      final now = DateTime.now().toUtc();
      final featuredIds = productRows.where((p) {
        final until = DateTime.tryParse((p['featured_until'] ?? '').toString());
        return until != null && until.isAfter(now);
      }).map((p) => p['id'].toString()).toSet();
      var views = <Map<String,dynamic>>[];
      var messages = <Map<String,dynamic>>[];
      var completedItems = <Map<String,dynamic>>[];
      if (ids.isNotEmpty) {
        views = List<Map<String,dynamic>>.from(await _db.from('product_views').select('id,product_id').eq('seller_id', user.id));
        messages = List<Map<String,dynamic>>.from(await _db.from('product_chat_messages').select('id,product_id').eq('recipient_id', user.id));
        completedItems = List<Map<String,dynamic>>.from(await _db.from('order_items').select('id,quantity,product_id,orders!inner(status)').eq('seller_id', user.id).eq('orders.status','completed'));
      }
      if (!mounted) return;
      setState(() {
        _active = active;
        _sold = completedItems.fold<int>(0, (sum, row) => sum + (int.tryParse((row['quantity'] ?? 1).toString()) ?? 1));
        _views = views.length;
        _messages = messages.length;
        _featured = featuredIds.length;
        _featuredViews = views.where((v) => featuredIds.contains(v['product_id'].toString())).length;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = 'Analytics could not be loaded. Make sure the latest SokoLink database update is active. $e'; _loading = false; });
    }
  }
  Widget _metric(String label, int value, IconData icon) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: const Color(0xFF1769E0), size: 25),
      const SizedBox(height: 12),
      Text(value.toString(), style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(color: Colors.black54)),
    ])),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Seller performance'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
    body: _loading ? const Center(child: CircularProgressIndicator())
      : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
      : ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Your shop at a glance', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        const Text('Views are counted once per signed-in visitor per listing every 24 hours.', style: TextStyle(color: Colors.black54, fontSize: 12)),
        const SizedBox(height: 14),
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.45, children: [
          _metric('Product views', _views, Icons.visibility_outlined),
          _metric('Buyer messages', _messages, Icons.chat_bubble_outline),
          _metric('Active listings', _active, Icons.inventory_2_outlined),
          _metric('Items sold', _sold, Icons.shopping_bag_outlined),
        ]),
        const SizedBox(height: 18),
        Card(child: ListTile(
          leading: const Icon(Icons.campaign_outlined, color: Color(0xFF1769E0)),
          title: Text('Featured listings: $_featured'),
          subtitle: Text('Views received by featured listings: $_featuredViews'),
        )),
        const SizedBox(height: 8),
        const Text('Featured performance counts views while a listing has an active featured period. Payment and ad-spend return calculations will be added when paid promotion tracking is enabled.', style: TextStyle(color: Colors.black54, fontSize: 12)),
      ]),
  );
}

class MarketplaceReportDialog {
  static Future<bool> show(BuildContext context, {required String targetType, String? productId, String? reportedUserId}) async {
    final db = Supabase.instance.client;
    final user = db.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in before submitting a report.')));
      return false;
    }
    String reason = 'Suspicious or misleading listing';
    final details = TextEditingController();
    final form = GlobalKey<FormState>();
    final reasons = targetType == 'listing'
      ? ['Suspicious or misleading listing','Prohibited or unsafe item','Fake photos or incorrect details','Spam or duplicate listing','Other']
      : ['Suspected scam or fraud','Harassment or abusive behaviour','Impersonation or fake identity','Spam or suspicious account','Other'];
    final submitted = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      title: Text(targetType == 'listing' ? 'Report this listing' : 'Report this account'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: reason, isExpanded: true, decoration: const InputDecoration(labelText: 'Reason'),
          items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
          onChanged: (v) => setDialog(() => reason = v ?? reasons.first),
        ),
        const SizedBox(height: 10),
        TextFormField(controller: details, maxLines: 4, maxLength: 2000, decoration: const InputDecoration(labelText: 'Additional details (optional)')),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          try {
            await db.from('marketplace_reports').insert({
              'reporter_id': user.id, 'target_type': targetType,
              'product_id': targetType == 'listing' ? productId : null,
              'reported_user_id': targetType == 'account' ? reportedUserId : null,
              'reason': reason, 'details': details.text.trim(),
            });
            if (ctx.mounted) Navigator.pop(ctx, true);
          } catch (_) {
            if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Report could not be submitted. Please try again.')));
          }
        }, child: const Text('Submit report')),
      ],
    )));
    details.dispose();
    if (submitted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thank you. Your report has been sent to the SokoLink safety team.')));
    }
    return submitted == true;
  }
}

class MarketplaceReportsPage extends StatefulWidget {
  const MarketplaceReportsPage({super.key});
  @override
  State<MarketplaceReportsPage> createState() => _MarketplaceReportsPageState();
}
class _MarketplaceReportsPageState extends State<MarketplaceReportsPage> {
  final _db = Supabase.instance.client;
  bool _loading = true;
  String? _error;
  List<Map<String,dynamic>> _rows = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final rows = await _db.from('marketplace_reports').select().order('created_at', ascending: false).limit(100);
      if (mounted) setState(() { _rows = List<Map<String,dynamic>>.from(rows); _loading = false; });
    } catch (e) { if (mounted) setState(() { _error = e.toString(); _loading = false; }); }
  }
  Future<void> _setStatus(String id, String status) async {
    try {
      await _db.from('marketplace_reports').update({'status': status, 'reviewed_by': _db.auth.currentUser!.id, 'reviewed_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);
      await _load();
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update report status.'))); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Marketplace safety reports'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
    body: _loading ? const Center(child: CircularProgressIndicator())
      : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
      : _rows.isEmpty ? const Center(child: Text('No marketplace reports.'))
      : ListView.separated(padding: const EdgeInsets.all(12), itemCount: _rows.length, separatorBuilder: (_,__) => const Divider(),
        itemBuilder: (context, i) {
          final row = _rows[i];
          return ListTile(
            leading: Icon(row['target_type'] == 'listing' ? Icons.inventory_2_outlined : Icons.person_off_outlined, color: Colors.deepOrange),
            title: Text('${row['reason']} • ${row['status']}'),
            subtitle: Text('${row['target_type']} • ${row['details'] ?? ''}', maxLines: 3, overflow: TextOverflow.ellipsis),
            onTap: () => showDialog<void>(context: context, builder: (ctx) => AlertDialog(title: Text(row['reason'].toString()), content: Text('Report type: ${row['target_type']}\nDetails: ${row['details'] ?? 'None'}\nStatus: ${row['status']}'), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))])),
            trailing: PopupMenuButton<String>(onSelected: (v) => _setStatus(row['id'].toString(), v), itemBuilder: (_) => const [
              PopupMenuItem(value: 'under_review', child: Text('Under review')),
              PopupMenuItem(value: 'resolved', child: Text('Resolved')),
              PopupMenuItem(value: 'dismissed', child: Text('Dismissed')),
            ]),
          );
        }),
  );
}

class VerifiedSellersAdminPage extends StatefulWidget {
  const VerifiedSellersAdminPage({super.key});
  @override
  State<VerifiedSellersAdminPage> createState() => _VerifiedSellersAdminPageState();
}
class _VerifiedSellersAdminPageState extends State<VerifiedSellersAdminPage> {
  final _db = Supabase.instance.client;
  bool _loading = true;
  String? _error;
  List<Map<String,dynamic>> _applications = [];
  Set<String> _verified = {};
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final apps = await _db.from('seller_applications').select('user_id,business_name,location,status').eq('status','approved').order('reviewed_at', ascending: false);
      final badges = await _db.from('seller_verified_badges').select('seller_id');
      if (!mounted) return;
      setState(() {
        _applications = List<Map<String,dynamic>>.from(apps);
        _verified = List<Map<String,dynamic>>.from(badges).map((r) => r['seller_id'].toString()).toSet();
        _loading = false;
      });
    } catch (e) { if (mounted) setState(() { _error = e.toString(); _loading = false; }); }
  }
  Future<void> _toggle(String sellerId, bool add) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(add ? 'Award Verified Seller badge?' : 'Remove Verified Seller badge?'),
      content: Text(add
        ? 'Confirm that the seller identity and business details have been checked by SokoLink staff. Approval of seller registration alone is not enough.'
        : 'The public Verified Seller badge will be removed.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm'))],
    ));
    if (ok != true) return;
    try {
      if (add) {
        await _db.from('seller_verified_badges').insert({'seller_id': sellerId});
      } else {
        await _db.from('seller_verified_badges').delete().eq('seller_id', sellerId);
      }
      await _load();
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update seller verification.'))); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Verified seller review'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
    body: _loading ? const Center(child: CircularProgressIndicator())
      : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
      : _applications.isEmpty ? const Center(child: Text('No approved seller applications yet.'))
      : ListView.separated(padding: const EdgeInsets.all(12), itemCount: _applications.length, separatorBuilder: (_,__) => const Divider(),
        itemBuilder: (context, i) {
          final row = _applications[i]; final id = row['user_id'].toString(); final verified = _verified.contains(id);
          return ListTile(
            leading: Icon(verified ? Icons.verified : Icons.storefront_outlined, color: verified ? Colors.blue : Colors.grey),
            title: Text(row['business_name']?.toString() ?? 'Seller'),
            subtitle: Text('${row['location'] ?? ''} • Seller ID: ${id.substring(0, 8)}'),
            trailing: TextButton(onPressed: () => _toggle(id, !verified), child: Text(verified ? 'Remove badge' : 'Verify seller')),
          );
        }),
  );
}

class SharedProductPage extends StatefulWidget {
  const SharedProductPage({super.key, required this.productId});
  final String productId;
  @override
  State<SharedProductPage> createState() => _SharedProductPageState();
}
class _SharedProductPageState extends State<SharedProductPage> {
  bool _loading = true;
  String? _error;
  Map<String,dynamic>? _product;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final db = Supabase.instance.client;
      final rows = await db.from('marketplace_products').select('id,name,category,description,price_amount,price_currency,location,image_url,image_urls,video_url,condition,seller_id').eq('id', widget.productId).maybeSingle();
      if (rows == null) throw StateError('This listing is no longer available.');
      if (mounted) setState(() { _product = Map<String,dynamic>.from(rows); _loading = false; });
      if (Supabase.instance.client.auth.currentUser != null) {
        await db.rpc('record_product_view', params: {'p_product_id': widget.productId});
      }
    } catch (e) { if (mounted) setState(() { _error = e.toString(); _loading = false; }); }
  }
  @override
  Widget build(BuildContext context) {
    final p = _product;
    final image = (p?['image_urls'] as List?)?.isNotEmpty == true ? (p!['image_urls'] as List).first.toString() : p?['image_url']?.toString();
    return Scaffold(
      appBar: AppBar(title: const Text('SokoLink product')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
        : ListView(padding: const EdgeInsets.all(18), children: [
          if (image != null && image.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.network(image, height: 240, fit: BoxFit.cover, errorBuilder: (_,__,___) => const SizedBox(height: 150, child: Icon(Icons.broken_image_outlined)))),
          const SizedBox(height: 16),
          Text(p!['name'].toString(), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          Text('TZS ${p['price_amount'] ?? 0} • ${p['location'] ?? ''}', style: const TextStyle(color: Color(0xFF1769E0), fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text(p['description']?.toString() ?? ''),
          const SizedBox(height: 18),
          const Text('Safety reminder: meet in a public place, inspect the item before paying, and report suspicious listings. SokoLink does not hold payments for this transaction.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: Supabase.instance.client.auth.currentUser == null ? null : () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ProductChatPage(productId: widget.productId, productName: p['name'].toString()))),
            icon: const Icon(Icons.chat_bubble_outline), label: const Text('Chat with seller'),
          ),
          OutlinedButton.icon(
            onPressed: () => MarketplaceReportDialog.show(context, targetType: 'listing', productId: widget.productId),
            icon: const Icon(Icons.flag_outlined), label: const Text('Report listing'),
          ),
        ]),
    );
  }
}
