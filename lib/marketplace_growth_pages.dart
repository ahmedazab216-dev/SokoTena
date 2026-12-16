import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'product_chat_page.dart';
import 'marketplace_report_dialog.dart';

/// Returns whether an event timestamp belongs to the selected analytics range.
/// A null cutoff represents all-time reporting; missing timestamps are excluded
/// from bounded ranges rather than being guessed.
bool sellerAnalyticsTimestampInRange(String? rawTimestamp, DateTime? cutoff) {
  if (cutoff == null) return true;
  final timestamp = DateTime.tryParse(rawTimestamp ?? '');
  return timestamp != null && !timestamp.isBefore(cutoff);
}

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
  final String languageCode;
  const SellerAnalyticsPage({super.key, this.languageCode = 'en'});
  @override
  State<SellerAnalyticsPage> createState() => _SellerAnalyticsPageState();
}
class _SellerAnalyticsPageState extends State<SellerAnalyticsPage> {
  final _db = Supabase.instance.client;
  bool _loading = true;
  String? _error;
  int _active = 0, _sold = 0, _views = 0, _messages = 0, _featured = 0, _featuredViews = 0;
  int _rangeDays = 30;
  List<Map<String, dynamic>> _topProducts = [];

  String _t(String key) {
    const translations = <String, Map<String, String>>{
      'sw': {
        'Seller performance':'Utendaji wa muuzaji','Your shop at a glance':'Muhtasari wa duka lako',
        'Views are counted once per signed-in visitor per listing every 24 hours.':'Mionekano huhesabiwa mara moja kwa mgeni aliyeingia kwa kila tangazo ndani ya saa 24.',
        'Product views':'Mionekano ya bidhaa','Buyer messages':'Ujumbe wa wanunuzi','Active listings':'Matangazo yanayotumika','Items sold':'Bidhaa zilizouzwa','Featured listings':'Matangazo yaliyoangaziwa','Views received by featured listings':'Mionekano ya matangazo yaliyoangaziwa',
        'Top listings':'Matangazo bora','Listing-level activity will appear here when customers view or message about your products.':'Shughuli za tangazo zitaonekana hapa wateja wanapotazama au kutuma ujumbe.',
        'views':'mionekano','buyer messages':'ujumbe wa wanunuzi',
        'Top listings are ranked by recorded product views. Message counts include messages received by this seller; no buyer identities are shown.':'Matangazo bora hupangwa kwa idadi ya mionekano iliyorekodiwa. Idadi ya ujumbe inajumuisha ujumbe uliopokelewa na muuzaji huyu; utambulisho wa wanunuzi hauonyeshwi.',
        'Featured performance counts views while a listing has an active featured period. Payment and ad-spend return calculations will be added when paid promotion tracking is enabled.':'Utendaji wa matangazo yaliyoangaziwa hupima idadi ya mara yalipotazamwa wakati tangazo limeangaziwa. Hesabu za malipo na faida ikilinganishwa na gharama za matangazo zitaongezwa ufuatiliaji wa matangazo ya kulipia utakapoanzishwa.',
        'Sign in to view seller analytics.':'Ingia ili kuona takwimu za muuzaji.',
        '7 days':'Siku 7','30 days':'Siku 30','90 days':'Siku 90','All time':'Muda wote','Engagement period applies to views and messages only. Active listings are current; completed sales are lifetime totals.':'Kipindi hiki kinatumika kwa mionekano na ujumbe pekee. Matangazo ni ya sasa; mauzo yaliyokamilika ni jumla ya muda wote.',
      },
      'fr': {
        'Seller performance':'Performances du vendeur','Your shop at a glance':'Aperçu de votre boutique',
        'Views are counted once per signed-in visitor per listing every 24 hours.':'Une vue est comptée une fois par visiteur connecté et par annonce toutes les 24 heures.',
        'Product views':'Vues des produits','Buyer messages':'Messages des acheteurs','Active listings':'Annonces actives','Items sold':'Articles vendus','Featured listings':'Annonces mises en avant','Views received by featured listings':'Vues des annonces mises en avant',
        'Top listings':'Meilleures annonces','Listing-level activity will appear here when customers view or message about your products.':'L’activité des annonces apparaîtra ici lorsque les clients consulteront vos produits ou vous écriront.',
        'views':'vues','buyer messages':'messages d’acheteurs',
        'Top listings are ranked by recorded product views. Message counts include messages received by this seller; no buyer identities are shown.':'Les annonces sont classées selon les vues enregistrées. Les messages comptabilisés sont ceux reçus par ce vendeur ; aucune identité d’acheteur n’est affichée.',
        'Featured performance counts views while a listing has an active featured period. Payment and ad-spend return calculations will be added when paid promotion tracking is enabled.':'Les performances des annonces mises en avant comptent les vues pendant leur période active. Les calculs de paiement et de retour sur dépenses seront ajoutés lorsque le suivi de promotion payante sera activé.',
        'Sign in to view seller analytics.':'Connectez-vous pour consulter les statistiques du vendeur.',
        '7 days':'7 jours','30 days':'30 jours','90 days':'90 jours','All time':'Depuis toujours','Engagement period applies to views and messages only. Active listings are current; completed sales are lifetime totals.':'La période concerne uniquement les vues et messages. Les annonces sont actuelles ; les ventes terminées sont cumulées depuis le début.',
      },
      'ar': {
        'Seller performance':'أداء البائع','Your shop at a glance':'نظرة عامة على متجرك',
        'Views are counted once per signed-in visitor per listing every 24 hours.':'يُحتسب المشاهد مرة واحدة لكل زائر مسجل لكل إعلان خلال 24 ساعة.',
        'Product views':'مشاهدات المنتجات','Buyer messages':'رسائل المشترين','Active listings':'الإعلانات النشطة','Items sold':'المنتجات المباعة','Featured listings':'الإعلانات المميزة','Views received by featured listings':'مشاهدات الإعلانات المميزة',
        'Top listings':'أفضل الإعلانات','Listing-level activity will appear here when customers view or message about your products.':'سيظهر نشاط الإعلانات هنا عندما يشاهد العملاء منتجاتك أو يرسلون رسائل بشأنها.',
        'views':'مشاهدة','buyer messages':'رسائل المشترين',
        'Top listings are ranked by recorded product views. Message counts include messages received by this seller; no buyer identities are shown.':'تُرتب الإعلانات حسب المشاهدات المسجلة. تشمل أعداد الرسائل ما استلمه هذا البائع دون إظهار هويات المشترين.',
        'Featured performance counts views while a listing has an active featured period. Payment and ad-spend return calculations will be added when paid promotion tracking is enabled.':'يُحتسب أداء الإعلانات المميزة من المشاهدات خلال فترة التمييز. ستُضاف حسابات المدفوعات والعائد على الإنفاق عند تفعيل تتبع الترويج المدفوع.',
        'Sign in to view seller analytics.':'سجّل الدخول لعرض إحصاءات البائع.',
        '7 days':'7 أيام','30 days':'30 يوماً','90 days':'90 يوماً','All time':'كل الوقت','Engagement period applies to views and messages only. Active listings are current; completed sales are lifetime totals.':'الفترة المحددة تخص المشاهدات والرسائل فقط. الإعلانات النشطة حالية والمبيعات المكتملة إجمالي تراكمي منذ البداية.',
      },
    };
    return translations[widget.languageCode.toLowerCase()]?[key] ?? key;
  }
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final user = _db.auth.currentUser;
      if (user == null) throw StateError(_t('Sign in to view seller analytics.'));
      final products = await _db.from('products').select('id,name,is_active,featured_until').eq('seller_id', user.id);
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
        views = List<Map<String,dynamic>>.from(await _db.from('product_views').select('id,product_id,viewed_at').eq('seller_id', user.id));
        messages = List<Map<String,dynamic>>.from(await _db.from('product_chat_messages').select('id,product_id,created_at').eq('recipient_id', user.id));
        completedItems = List<Map<String,dynamic>>.from(await _db.from('order_items').select('id,quantity,product_id,orders!inner(status)').eq('seller_id', user.id).eq('orders.status','completed'));
      }
      views = views.map((row) => {...row, 'created_at': row['viewed_at']}).toList();
      final cutoff = _rangeDays == 0 ? null : now.subtract(Duration(days: _rangeDays));\n      bool isInSelectedRange(Map<String, dynamic> row) {\n        if (cutoff == null) return true;\n        final createdAt = DateTime.tryParse((row['created_at'] ?? '').toString());\n        return createdAt != null && !createdAt.isBefore(cutoff);\n      }\n      final filteredViews = views.where(isInSelectedRange).toList();\n      final filteredMessages = messages.where(isInSelectedRange).toList();\n      final performanceByProduct = <String, Map<String, dynamic>>{
        for (final product in productRows)
          product['id'].toString(): {
            'name': (product['name'] ?? 'Listing').toString(),
            'views': 0,
            'messages': 0,
          },
      };
      for (final view in filteredViews) {
        final id = view['product_id'].toString();
        if (performanceByProduct.containsKey(id)) {
          performanceByProduct[id]!['views'] = (performanceByProduct[id]!['views'] as int) + 1;
        }
      }
      for (final message in filteredMessages) {
        final id = message['product_id'].toString();
        if (performanceByProduct.containsKey(id)) {
          performanceByProduct[id]!['messages'] = (performanceByProduct[id]!['messages'] as int) + 1;
        }
      }
      final topProducts = performanceByProduct.entries.map((entry) => {
        'id': entry.key,
        ...entry.value,
      }).toList()
        ..sort((a, b) => (b['views'] as int).compareTo(a['views'] as int));

      if (!mounted) return;
      setState(() {
        _topProducts = topProducts.take(5).toList();
        _active = active;
        _sold = completedItems.fold<int>(0, (sum, row) => sum + (int.tryParse((row['quantity'] ?? 1).toString()) ?? 1));
        _views = views.length;
        _messages = messages.length;
        _featured = featuredIds.length;
        _featuredViews = filteredViews.where((v) => featuredIds.contains(v['product_id'].toString())).length;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = 'Analytics could not be loaded. Make sure the latest SokoLink database update is active. $e'; _loading = false; });
    }
  }
  Widget _metric(String label, int value, IconData icon) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: const Color(0xFF1EB53A), size: 25),
      const SizedBox(height: 12),
      Text(value.toString(), style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(color: Colors.black54)),
    ])),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_t('Seller performance')), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
    body: _loading ? const Center(child: CircularProgressIndicator())
      : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
      : ListView(padding: const EdgeInsets.all(16), children: [
        Text(_t('Your shop at a glance'), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(_t('Views are counted once per signed-in visitor per listing every 24 hours.'), style: TextStyle(color: Colors.black54, fontSize: 12)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          for (final option in <int>[7, 30, 90, 0])
            ChoiceChip(
              label: Text(_t(option == 0 ? 'All time' : option == 7 ? '7 days' : option == 30 ? '30 days' : '90 days')),
              selected: _rangeDays == option,
              onSelected: (_) {
                setState(() { _rangeDays = option; _loading = true; });
                _load();
              },
            ),
        ]),
        const SizedBox(height: 6),
        Text(_t('Engagement period applies to views and messages only. Active listings are current; completed sales are lifetime totals.'), style: const TextStyle(color: Colors.black54, fontSize: 11)),
        const SizedBox(height: 14),
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.45, children: [
          _metric(_t('Product views'), _views, Icons.visibility_outlined),
          _metric(_t('Buyer messages'), _messages, Icons.chat_bubble_outline),
          _metric(_t('Active listings'), _active, Icons.inventory_2_outlined),
          _metric(_t('Items sold'), _sold, Icons.shopping_bag_outlined),
        ]),
        const SizedBox(height: 18),
        Card(child: ListTile(
          leading: const Icon(Icons.campaign_outlined, color: Color(0xFF1EB53A)),
          title: Text('${_t('Featured listings')}: $_featured'),
          subtitle: Text('${_t('Views received by featured listings')}: $_featuredViews'),
        )),
        const SizedBox(height: 8),
        Text(_t('Featured performance counts views while a listing has an active featured period. Payment and ad-spend return calculations will be added when paid promotion tracking is enabled.'), style: const TextStyle(color: Colors.black54, fontSize: 12)),
        const SizedBox(height: 18),
        Text(_t('Top listings'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        if (_topProducts.isEmpty)
          Text(_t('Listing-level activity will appear here when customers view or message about your products.'), style: TextStyle(color: Colors.black54))
        else
          ..._topProducts.map((item) => Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined, color: Color(0xFF1EB53A)),
              title: Text(item['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${item['views']} ${_t('views')} • ${item['messages']} ${_t('buyer messages')}'),
            ),
          )),
        Text(_t('Top listings are ranked by recorded product views. Message counts include messages received by this seller; no buyer identities are shown.'), style: TextStyle(color: Colors.black54, fontSize: 12)),
      ]),
  );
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
  Future<void> _reply(Map<String,dynamic> row) async {
    final controller = TextEditingController(text: (row['admin_reply'] ?? '').toString());
    final reply = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Reply to report'),
      content: TextField(controller: controller, maxLines: 4, maxLength: 1200, decoration: const InputDecoration(hintText: 'Write a clear update for the customer')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save reply')),
      ],
    ));
    controller.dispose();
    if (reply == null) return;
    try {
      await _db.from('marketplace_reports').update({
        'admin_reply': reply,
        'reviewed_by': _db.auth.currentUser!.id,
        'reviewed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', row['id'].toString());
      await _load();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save the support reply.')));
    }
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
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Reply to customer', onPressed: () => _reply(row), icon: const Icon(Icons.reply_outlined)),
              PopupMenuButton<String>(onSelected: (v) => _setStatus(row['id'].toString(), v), itemBuilder: (_) => const [
                PopupMenuItem(value: 'under_review', child: Text('Under review')),
                PopupMenuItem(value: 'resolved', child: Text('Resolved')),
                PopupMenuItem(value: 'dismissed', child: Text('Dismissed')),
              ]),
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
            leading: Icon(verified ? Icons.verified : Icons.storefront_outlined, color: verified ? Color(0xFF0B5D1E) : Colors.grey),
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
          Text('TZS ${p['price_amount'] ?? 0} • ${p['location'] ?? ''}', style: const TextStyle(color: Color(0xFF1EB53A), fontWeight: FontWeight.bold)),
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


class SafetyCenterPage extends StatelessWidget {
  const SafetyCenterPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SokoLink Safety Center')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Stay safe when buying and selling', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      const Text('Use these steps before meeting a buyer or seller:', style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 14),
      _SafetyTip(icon: Icons.location_on_outlined, title: 'Meet in a public place', body: 'Choose a busy, well-lit public location. Avoid isolated places and tell someone where you are going.'),
      _SafetyTip(icon: Icons.visibility_outlined, title: 'Inspect before paying', body: 'Check the item, test it where possible, and confirm that it matches the listing before handing over money.'),
      _SafetyTip(icon: Icons.lock_outline, title: 'Protect your account', body: 'Never share passwords, one-time codes, PINs or banking details with another user.'),
      _SafetyTip(icon: Icons.payments_outlined, title: 'Avoid advance-payment pressure', body: 'Be cautious if someone demands a deposit, asks you to pay outside the agreed arrangement, or pressures you to act quickly.'),
      _SafetyTip(icon: Icons.chat_outlined, title: 'Keep communication in SokoLink', body: 'Use the in-app chat so you can refer to the conversation if you need help from support.'),
      _SafetyTip(icon: Icons.flag_outlined, title: 'Report suspicious behaviour', body: 'Open the listing or chat menu and report the listing or account. Our support team can review the report and update its status.'),
      const SizedBox(height: 10),
      const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('SokoLink currently provides marketplace communication and safety guidance. It does not hold money in escrow or guarantee a private transaction. Inspect items and agree on payment safely.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)))),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MyMarketplaceReportsPage())),
        icon: const Icon(Icons.assignment_outlined),
        label: const Text('Track my submitted reports'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: () async {
          final uri = Uri(scheme: 'mailto', path: 'animalslife1707@gmail.com', queryParameters: {'subject': 'SokoLink Support'});
          final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (!opened && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No email app is available on this device. Please use in-app reports.')));
          }
        },
        icon: const Icon(Icons.email_outlined),
        label: const Text('Contact SokoLink support by email'),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text('animalslife1707@gmail.com', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12)),
      ),
    ]),
  );
}

class _SafetyTip extends StatelessWidget {
  const _SafetyTip({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: const Color(0xFF1EB53A), size: 24),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(body, style: const TextStyle(color: Colors.black54, height: 1.35)),
      ])),
    ])),
  );
}

class MyMarketplaceReportsPage extends StatefulWidget {
  const MyMarketplaceReportsPage({super.key});
  @override
  State<MyMarketplaceReportsPage> createState() => _MyMarketplaceReportsPageState();
}
class _MyMarketplaceReportsPageState extends State<MyMarketplaceReportsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String,dynamic>> _rows = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw StateError('Sign in to track your reports.');
      final rows = await Supabase.instance.client.from('marketplace_reports')
        .select('id,target_type,reason,details,status,admin_reply,created_at,reviewed_at')
        .eq('reporter_id', user.id).order('created_at', ascending: false);
      if (mounted) setState(() { _rows = List<Map<String,dynamic>>.from(rows); _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }
  Color _statusColor(String status) {
    if (status == 'resolved') return Colors.green;
    if (status == 'dismissed') return Colors.grey;
    if (status == 'under_review') return Colors.orange;
    return const Color(0xFF1EB53A);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My reports'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
    body: _loading ? const Center(child: CircularProgressIndicator())
      : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
      : _rows.isEmpty ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('You have not submitted any marketplace reports yet. Open a listing or chat to report a concern.')))
      : ListView.separated(padding: const EdgeInsets.all(14), itemCount: _rows.length, separatorBuilder: (_,__) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final row = _rows[i];
          final status = (row['status'] ?? 'received').toString();
          final created = DateTime.tryParse((row['created_at'] ?? '').toString())?.toLocal();
          return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(row['reason'].toString(), style: const TextStyle(fontWeight: FontWeight.w800))),
              Chip(label: Text(status.replaceAll('_',' ').toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)), backgroundColor: _statusColor(status)),
            ]),
            Text('${row['target_type']} • ${created == null ? '' : created.toString().split('.').first}', style: const TextStyle(color: Colors.black54, fontSize: 11)),
            if ((row['details'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(row['details'].toString())),
            if ((row['admin_reply'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('Support reply: ${row['admin_reply']}', style: const TextStyle(fontWeight: FontWeight.w600))),
          ])));
        }),
  );
}
