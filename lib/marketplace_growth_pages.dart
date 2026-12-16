import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
        views = List<Map<String,dynamic>>.from(await _db.from('product_views').select('id,product_id').eq('seller_id', user.id));
        messages = List<Map<String,dynamic>>.from(await _db.from('product_chat_messages').select('id,product_id').eq('recipient_id', user.id));
        completedItems = List<Map<String,dynamic>>.from(await _db.from('order_items').select('id,quantity,product_id,orders!inner(status)').eq('seller_id', user.id).eq('orders.status','completed'));
      }
      final performanceByProduct = <String, Map<String, dynamic>>{
        for (final product in productRows)
          product['id'].toString(): {
            'name': (product['name'] ?? 'Listing').toString(),
            'views': 0,
            'messages': 0,
          },
      };
      for (final view in views) {
        final id = view['product_id'].toString();
        if (performanceByProduct.containsKey(id)) {
          performanceByProduct[id]!['views'] = (performanceByProduct[id]!['views'] as int) + 1;
        }
      }
      for (final message in messages) {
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
        _featuredViews = views.where((v) => featuredIds.contains(v['product_id'].toString())).length;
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
              IconButton(tooltip: 'Reply to report', onPressed: () => _reply(row), icon: const Icon(Icons.reply_outlined)),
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
  List<Map<String,dynamic>> _rows = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final rows = await _db.from('seller_verified_badges').select('seller_id,created_at').order('created_at', ascending: false).limit(100);
      if (mounted) setState(() { _rows = List<Map<String,dynamic>>.from(rows); _loading = false; });
    } catch (e) { if (mounted) setState(() { _error = e.toString(); _loading = false; }); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Verified sellers'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
    body: _loading ? const Center(child: CircularProgressIndicator())
      : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
      : ListView.builder(itemCount: _rows.length, itemBuilder: (context, i) {
        final row = _rows[i];
        return ListTile(title: Text(row['seller_id'].toString()), subtitle: Text('Verified ${row['created_at']}'));
      }),
  );
}
