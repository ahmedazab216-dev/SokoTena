import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/profile_role_cache.dart';
import 'return_request_transition_rules.dart';
import 'money_formatter.dart';
import 'my_listings_orders_page.dart';
import 'seller_inbox_page.dart';

String sellerAccountText(String languageCode, String key) {
  const copy = <String, Map<String, String>>{
    'en': {
      'marketplaceListingsOrders':'Marketplace listings & orders',
      'marketplaceListingsOrdersNote':'Manage your C2C listings, visibility and incoming orders',
      'sellerMessages':'Seller messages',
      'sellerMessagesNote':'View buyer conversations and messages waiting for your reply',
      'sellerAccount':'Seller account','refresh':'Refresh',
      'moneyNotice':'These are marketplace records, not a stored-money account. SokoLink does not hold, freeze, release, or transfer money sent directly between users.',
      'pending':'Pending order value','completed':'Recorded completed sales','completedItems':'completed seller item(s)',
      'points':'Reward points','notActive':'Not active yet','pointsNote':'Non-cash points; no cash-out',
      'openCases':'Your open protection cases','caseReview':'Protection case review',
      'caseReviewNote':'Review and resolve buyer-protection reports',
      'receiptNotice':'A buyer receipt confirmation updates the order record only. Payment verification and any external transfer are handled separately.',
      'featured':'Featured',
    },
    'sw': {
      'marketplaceListingsOrders':'Matangazo na oda za soko',
      'marketplaceListingsOrdersNote':'Dhibiti matangazo yako ya C2C, mwonekano na oda zinazoingia',
      'sellerMessages':'Ujumbe wa muuzaji',
      'sellerMessagesNote':'Tazama mazungumzo ya wanunuzi na ujumbe unaosubiri jibu lako',
      'sellerAccount':'Akaunti ya muuzaji','refresh':'Onyesha upya',
      'moneyNotice':'Hizi ni rekodi za soko, si akaunti ya kuhifadhi fedha. SokoLink haishikilii, haigandishi, haitoi wala kuhamisha fedha zinazotumwa moja kwa moja kati ya watumiaji.',
      'pending':'Thamani ya oda zinazosubiri','completed':'Mauzo yaliyokamilika yaliyorekodiwa','completedItems':'bidhaa za muuzaji zilizokamilika',
      'points':'Pointi za zawadi','notActive':'Bado haijaanza','pointsNote':'Pointi zisizo fedha; hakuna kutoa fedha',
      'openCases':'Malalamiko yako yaliyo wazi','caseReview':'Mapitio ya malalamiko',
      'caseReviewNote':'Kagua na utatue ripoti za ulinzi wa mnunuzi',
      'receiptNotice':'Uthibitisho wa mnunuzi kupokea bidhaa husasisha rekodi ya oda pekee. Uthibitishaji wa malipo na uhamisho wowote wa nje hushughulikiwa kando.',
      'featured':'Zilizoangaziwa',
    },
    'fr': {
      'marketplaceListingsOrders':'Annonces et commandes de la marketplace',
      'marketplaceListingsOrdersNote':'Gérez vos annonces C2C, leur visibilité et les commandes entrantes',
      'sellerMessages':'Messages du vendeur',
      'sellerMessagesNote':'Consultez les conversations des acheteurs et les messages en attente de réponse',
      'sellerAccount':'Compte vendeur','refresh':'Actualiser',
      'moneyNotice':'Ces données sont des registres de la marketplace, pas un compte de dépôt. SokoLink ne détient, ne bloque, ne libère ni ne transfère les fonds envoyés directement entre utilisateurs.',
      'pending':'Valeur des commandes en attente','completed':'Ventes terminées enregistrées','completedItems':'article(s) vendeur terminé(s)',
      'points':'Points de récompense','notActive':'Pas encore actif','pointsNote':'Points non monétaires ; aucun retrait',
      'openCases':'Vos dossiers de protection ouverts','caseReview':'Examen des dossiers de protection',
      'caseReviewNote':'Examiner et résoudre les signalements de protection des acheteurs',
      'receiptNotice':'La confirmation de réception met uniquement à jour la commande. La vérification du paiement et tout transfert externe sont traités séparément.',
      'featured':'À la une',
    },
    'ar': {
      'marketplaceListingsOrders':'إعلانات السوق والطلبات',
      'marketplaceListingsOrdersNote':'إدارة إعلاناتك وظهورها والطلبات الواردة',
      'sellerMessages':'رسائل البائع',
      'sellerMessagesNote':'عرض محادثات المشترين والرسائل التي تنتظر ردك',
      'sellerAccount':'حساب البائع','refresh':'تحديث',
      'moneyNotice':'هذه سجلات للمعاملات داخل السوق وليست حساباً لحفظ الأموال. لا تحتفظ SokoLink بالأموال المرسلة مباشرة بين المستخدمين ولا تجمدها أو تطلقها أو تحولها.',
      'pending':'قيمة الطلبات المعلقة','completed':'المبيعات المكتملة المسجلة','completedItems':'منتجات مكتملة للبائع',
      'points':'نقاط المكافآت','notActive':'غير مفعّلة بعد','pointsNote':'نقاط غير نقدية؛ لا يوجد سحب نقدي',
      'openCases':'حالات الحماية المفتوحة','caseReview':'مراجعة حالات الحماية',
      'caseReviewNote':'مراجعة بلاغات حماية المشتري وحلها',
      'receiptNotice':'تأكيد المشتري للاستلام يحدّث سجل الطلب فقط. يتم التحقق من الدفع وأي تحويل خارجي بشكل منفصل.',
      'featured':'مميزة',
    },
  };
  final language = copy.containsKey(languageCode) ? languageCode : 'en';
  return copy[language]![key] ?? copy['en']![key] ?? key;
}

/// Seller-facing activity summary. Monetary figures are records only:
/// SokoLink does not hold, freeze, release, or transfer these funds.
class SellerAccountPage extends StatefulWidget {
  const SellerAccountPage({super.key, this.languageCode = 'en'});
  final String languageCode;
  @override
  State<SellerAccountPage> createState() => _SellerAccountPageState();
}

class _SellerAccountPageState extends State<SellerAccountPage> {
  late Future<_SellerAccountSnapshot> _snapshot;
  StreamSubscription<List<Map<String, dynamic>>>? _orderUpdates;
  @override
  void initState() {
    super.initState();
    _snapshot = _load();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      _orderUpdates = Supabase.instance.client.from('orders')
          .stream(primaryKey: ['id']).listen((_) {
        if (mounted) setState(() => _snapshot = _load());
      }, onError: (Object error) {
        debugPrint('SokoLink seller order realtime unavailable: $error');
      });
    }
  }
  @override
  void dispose() {
    _orderUpdates?.cancel();
    super.dispose();
  }

  Future<_SellerAccountSnapshot> _load() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) throw StateError('Please sign in to view your seller account.');
    final role = await ProfileRoleCache.getCurrentRole();
    final isStaff = ['owner', 'admin', 'support'].contains(role);

    final items = await client.from('order_items')
        .select('line_total_tzs,order_id,orders!inner(status,created_at)')
        .eq('seller_id', user.id).order('order_id', ascending: false);
    final sellerOrderIds = items
        .map((raw) => '${(raw as Map)['order_id']}')
        .toSet()
        .toList();
    final confirmedOrderIds = <String>{};
    var receiptRecordsAvailable = false;
    if (sellerOrderIds.isNotEmpty) {
      try {
        final receipts = await client.from('order_receipt_confirmations')
            .select('order_id')
            .inFilter('order_id', sellerOrderIds);
        confirmedOrderIds.addAll(
          receipts.map((raw) => '${(raw as Map)['order_id']}'),
        );
        receiptRecordsAvailable = true;
      } catch (_) {
        // The receipt-confirmation migration may not be deployed yet.
      }
    }
    var pending = 0, completed = 0, completedCount = 0;
    for (final raw in items) {
      final row = Map<String, dynamic>.from(raw as Map);
      final amount = int.tryParse('${row['line_total_tzs']}') ?? 0;
      final order = Map<String, dynamic>.from(row['orders'] as Map);
      final orderId = '${row['order_id']}';
      final status = '${order['status']}';
      final isReceiptConfirmed = receiptRecordsAvailable
          ? confirmedOrderIds.contains(orderId)
          : status == 'completed';
      if (isReceiptConfirmed) { completed += amount; completedCount++; }
      else if (!['cancelled', 'returned', 'refunded'].contains(status)) { pending += amount; }
    }
    var listings = <Map<String, dynamic>>[];
    var inventoryAvailable = false;
    try {
      const pageSize = 30;
      final page = await client.from('products')
          .select('id,name,category,description,price_tzs,price_amount,location,is_active,image_url,image_urls,video_url,condition,category_path,attributes,created_at,featured_until')
          .eq('seller_id', user.id)
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(0, pageSize - 1);
      listings = page.map((row) => Map<String, dynamic>.from(row)).toList();
      inventoryAvailable = true;
    } catch (_) {
      // Inventory access depends on the user's existing product RLS permissions.
    }
    var points = 0;
    var pointsAvailable = false;
    try {
      final ledger = await client.from('seller_points_ledger').select('points_delta').eq('seller_id', user.id);
      points = ledger.fold<int>(0, (sum, raw) {
        final row = Map<String, dynamic>.from(raw as Map);
        return sum + (int.tryParse('${row['points_delta']}') ?? 0);
      });
      pointsAvailable = ledger.isNotEmpty;
    } catch (_) {}
    var openCases = 0;
    var casesAvailable = false;
    try {
      // Include cases opened by either party on this seller's orders.
      // RLS still limits rows to actual order participants and authorized staff.
      if (sellerOrderIds.isNotEmpty) {
        final cases = await client.from('order_protection_cases').select('id,status')
            .inFilter('order_id', sellerOrderIds)
            .inFilter('status', ['open', 'under_review', 'waiting_for_buyer', 'waiting_for_seller']);
        openCases = cases.length;
      }
      casesAvailable = true;
    } catch (_) {}
    return _SellerAccountSnapshot(
      pendingOrderValue: pending, completedSalesValue: completed,
      completedSalesCount: completedCount,
      points: points, pointsAvailable: pointsAvailable,
      openCases: openCases, casesAvailable: casesAvailable, isStaff: isStaff,
      listings: listings, inventoryAvailable: inventoryAvailable,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(sellerAccountText(widget.languageCode, 'sellerAccount')), actions: [
      IconButton(tooltip: sellerAccountText(widget.languageCode, 'refresh'), onPressed: () => setState(() => _snapshot = _load()), icon: const Icon(Icons.refresh)),
    ]),
    body: FutureBuilder<_SellerAccountSnapshot>(
      future: _snapshot,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (state.hasError) return Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.info_outline, size: 42), const SizedBox(height: 12),
            Text('${state.error}', textAlign: TextAlign.center), const SizedBox(height: 12),
            FilledButton(onPressed: () => setState(() => _snapshot = _load()), child: const Text('Try again')),
          ]),
        ));
        final data = state.data!;
        return ListView(padding: const EdgeInsets.all(16), children: [
          _NoticeCard(icon: Icons.shield_outlined, text: sellerAccountText(widget.languageCode, 'moneyNotice')),
          const SizedBox(height: 14),
          Card(child: ListTile(
            leading: const Icon(Icons.inventory_2_outlined),
            title: Text(sellerAccountText(widget.languageCode, 'marketplaceListingsOrders')),
            subtitle: Text(sellerAccountText(widget.languageCode, 'marketplaceListingsOrdersNote')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => MyListingsOrdersPage(languageCode: widget.languageCode),
            )),
          )),
          Card(child: ListTile(
            leading: const Icon(Icons.inbox_outlined),
            title: Text(sellerAccountText(widget.languageCode, 'sellerMessages')),
            subtitle: Text(sellerAccountText(widget.languageCode, 'sellerMessagesNote')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => SellerInboxPage(languageCode: widget.languageCode),
            )),
          )),
          Card(child: ListTile(
            leading: const Icon(Icons.local_shipping_outlined),
            title: const Text('Manage customer orders'),
            subtitle: const Text('Confirm, prepare and dispatch paid orders'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const SellerOrdersPage(),
            )),
          )),
          const SizedBox(height: 8),
          _MetricCard(title: sellerAccountText(widget.languageCode, 'pending'), value: formatTzs(data.pendingOrderValue), icon: Icons.hourglass_top_rounded),
          _MetricCard(title: sellerAccountText(widget.languageCode, 'completed'), value: formatTzs(data.completedSalesValue), icon: Icons.check_circle_outline, subtitle: '${data.completedSalesCount} ${sellerAccountText(widget.languageCode, 'completedItems')}'),
                    _MetricCard(title: sellerAccountText(widget.languageCode, 'points'), value: data.pointsAvailable ? '${data.points}' : sellerAccountText(widget.languageCode, 'notActive'), icon: Icons.stars_outlined, subtitle: sellerAccountText(widget.languageCode, 'pointsNote')),
          _MetricCard(title: sellerAccountText(widget.languageCode, 'openCases'), value: data.casesAvailable ? '${data.openCases}' : sellerAccountText(widget.languageCode, 'notActive'), icon: Icons.support_agent),
          const SizedBox(height: 10),
          _SellerInventorySection(listings: data.listings, available: data.inventoryAvailable, languageCode: widget.languageCode, onChanged: () { if (mounted) setState(() => _snapshot = _load()); }),
          if (data.isStaff) ...[
            const SizedBox(height: 14),
            Card(child: ListTile(
              leading: const Icon(Icons.support_agent),
              title: Text(sellerAccountText(widget.languageCode, 'caseReview')),
              subtitle: Text(sellerAccountText(widget.languageCode, 'caseReviewNote')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const ProtectionCaseReviewPage(),
              )),
            )),
            Card(child: ListTile(
              leading: const Icon(Icons.assignment_return_outlined),
              title: const Text('Return request review'),
              subtitle: const Text('Review buyer return requests and record a decision'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const ReturnRequestReviewPage(),
              )),
            )),
          ],
          const SizedBox(height: 12),
          _NoticeCard(icon: Icons.info_outline, text: sellerAccountText(widget.languageCode, 'receiptNotice')),
        ]);
      },
    ),
  );
}

class _SellerAccountSnapshot {
  final int pendingOrderValue, completedSalesValue, completedSalesCount, points, openCases;
  final bool pointsAvailable, casesAvailable, isStaff, inventoryAvailable;
  final List<Map<String, dynamic>> listings;
  const _SellerAccountSnapshot({
    required this.pendingOrderValue, required this.completedSalesValue,
    required this.completedSalesCount,
    required this.points, required this.pointsAvailable,
    required this.openCases, required this.casesAvailable, required this.isStaff,
    required this.listings, required this.inventoryAvailable,
  });
}


class _SellerInventorySection extends StatefulWidget {
  const _SellerInventorySection({
    required this.listings,
    required this.available,
    required this.languageCode,
    required this.onChanged,
  });
  final List<Map<String, dynamic>> listings;
  final bool available;
  final String languageCode;
  final VoidCallback onChanged;

  @override
  State<_SellerInventorySection> createState() => _SellerInventorySectionState();
}

class _SellerInventorySectionState extends State<_SellerInventorySection> {
  static const int _pageSize = 30;
  String _filter = 'all';
  late List<Map<String, dynamic>> _items = List<Map<String, dynamic>>.from(widget.listings);
  bool _loadingMore = false;
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    _hasMore = widget.listings.length == _pageSize;
  }

  @override
  void didUpdateWidget(covariant _SellerInventorySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.listings, widget.listings)) {
      _items = List<Map<String, dynamic>>.from(widget.listings);
      _hasMore = widget.listings.length == _pageSize;
    }
  }

  Future<void> _loadMore() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final rows = await Supabase.instance.client.from('products')
          .select('id,name,category,description,price_tzs,price_amount,location,is_active,image_url,image_urls,video_url,condition,category_path,attributes,created_at,featured_until')
          .eq('seller_id', user.id)
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(_items.length, _items.length + _pageSize - 1);
      final page = rows.map((row) => Map<String, dynamic>.from(row)).toList();
      if (!mounted) return;
      setState(() {
        _items.addAll(page);
        _hasMore = page.length == _pageSize;
        _loadingMore = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _loadingMore = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load more listings: $error')),
        );
      }
    }
  }

  String _text(String key) {
    const copy = <String, Map<String, String>>{
      'en': {'title':'Your inventory','active':'Active','paused':'Paused','all':'All','featured':'Featured','unavailable':'Inventory is unavailable. Check your seller access and try refreshing.','empty':'No listings yet. Your products will appear here after you publish them.','noMatch':'No listings in this filter.','listed':'Listed','location':'Location'},
      'sw': {'title':'Bidhaa zako','active':'Zinazoonekana','paused':'Zilizosimamishwa','all':'Zote','featured':'Zilizoangaziwa','unavailable':'Orodha ya bidhaa haipatikani. Hakikisha una ruhusa ya muuzaji kisha ujaribu tena.','empty':'Bado huna bidhaa. Zitaonekana hapa baada ya kuzichapisha.','noMatch':'Hakuna bidhaa katika kichujio hiki.','listed':'Imeorodheshwa','location':'Eneo'},
      'fr': {'title':'Votre inventaire','active':'Actives','paused':'En pause','all':'Toutes','featured':'À la une','unavailable':'Inventaire indisponible. Vérifiez votre accès vendeur et réessayez.','empty':'Aucune annonce. Vos produits apparaîtront ici après publication.','noMatch':'Aucune annonce dans ce filtre.','listed':'Publiée','location':'Lieu'},
      'ar': {'title':'مخزونك','active':'نشطة','paused':'متوقفة','all':'الكل','featured':'مميزة','unavailable':'المخزون غير متاح. تحقق من صلاحية البائع ثم حاول التحديث.','empty':'لا توجد إعلانات بعد. ستظهر منتجاتك هنا بعد نشرها.','noMatch':'لا توجد إعلانات ضمن هذا التصنيف.','listed':'تاريخ النشر','location':'الموقع'},
    };
    final lang = copy.containsKey(widget.languageCode) ? widget.languageCode : 'en';
    return copy[lang]![key]!;
  }

  Future<void> _toggleListing(Map<String, dynamic> item) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      await Supabase.instance.client.from('products')
          .update({'is_active': item['is_active'] != true, 'updated_at': DateTime.now().toIso8601String()})
          .eq('id', item['id']).eq('seller_id', user.id);
      widget.onChanged();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update listing: ${error}')));
    }
  }

  Future<void> _editListing(Map<String, dynamic> item) async {
    final name = TextEditingController(text: '${item['name'] ?? ''}');
    final description = TextEditingController(text: '${item['description'] ?? ''}');
    final price = TextEditingController(text: '${item['price_amount'] ?? item['price_tzs'] ?? ''}');
    final location = TextEditingController(text: '${item['location'] ?? ''}');
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Edit listing'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Product name')),
        TextField(controller: description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
        TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (TZS)')),
        TextField(controller: location, decoration: const InputDecoration(labelText: 'Location')),
        const SizedBox(height: 8),
        const Text('Existing photos, video and category specifications are kept unchanged in this quick edit.', style: TextStyle(fontSize: 12)),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save changes')),
      ],
    ));
    if (saved == true && mounted) {
      final amount = int.tryParse(price.text.replaceAll(',', '').trim());
      if (name.text.trim().length < 3 || description.text.trim().isEmpty || amount == null || amount <= 0 || location.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a valid name, description, price and location.')));
      } else {
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) {
          try {
            await Supabase.instance.client.from('products').update({
              'name': name.text.trim(), 'description': description.text.trim(),
              'price_tzs': amount, 'price_amount': amount, 'location': location.text.trim(),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }).eq('id', item['id']).eq('seller_id', user.id);
            try {
              final review = await Supabase.instance.client.functions.invoke('sokolink-marketplace-ai', body: {
                'mode': 'listing_moderate', 'product_id': item['id'].toString(),
                'language': widget.languageCode,
              });
              final reviewData = review.data is Map ? Map<String,dynamic>.from(review.data as Map) : <String,dynamic>{};
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
                reviewData['approved'] == true
                  ? 'Listing updated and approved by AI.'
                  : 'Listing saved but remains hidden: ${reviewData['reason'] ?? reviewData['error'] ?? 'AI review is pending.'}',
              )));
            } catch (reviewError) {
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
                'Listing saved but remains hidden until AI review completes: $reviewError',
              )));
            }
            widget.onChanged();
          } catch (error) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save listing: ${error}')));
          }
        }
      }
    }
    name.dispose(); description.dispose(); price.dispose(); location.dispose();
  }

  Future<void> _archiveListing(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Remove listing from the marketplace?'),
      content: const Text('The listing will be hidden but kept in your account history so existing orders and transaction records remain safe.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep listing')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hide listing')),
      ],
    ));
    if (confirmed != true || !mounted) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      await Supabase.instance.client.from('products').update({
        'is_active': false, 'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', item['id']).eq('seller_id', user.id);
      widget.onChanged();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listing hidden. Existing order history is preserved.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not hide listing: ${error}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _items.where((item) => item['is_active'] == true).length;
    final paused = _items.length - active;
    final now = DateTime.now();
    final featured = _items.where((item) {
      final until = DateTime.tryParse('${item['featured_until'] ?? ''}');
      return until != null && until.isAfter(now);
    }).length;
    final visible = _items.where((item) {
      if (_filter == 'active') return item['is_active'] == true;
      if (_filter == 'paused') return item['is_active'] != true;
      return true;
    }).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.inventory_2_outlined),
            const SizedBox(width: 8),
            Expanded(child: Text(_text('title'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            Text('${_items.length}${_hasMore ? '+' : ''}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 12),
          if (!widget.available)
            Text(_text('unavailable'))
          else if (_items.isEmpty)
            Text(_text('empty'))
          else ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              _InventoryCount(label: _text('active'), count: active),
              _InventoryCount(label: _text('paused'), count: paused),
              _InventoryCount(label: _text('featured'), count: featured),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 6, children: [
              ChoiceChip(label: Text(_text('all')), selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
              ChoiceChip(label: Text(_text('active')), selected: _filter == 'active', onSelected: (_) => setState(() => _filter = 'active')),
              ChoiceChip(label: Text(_text('paused')), selected: _filter == 'paused', onSelected: (_) => setState(() => _filter = 'paused')),
            ]),
            const SizedBox(height: 8),
            if (visible.isEmpty)
              Text(_text('noMatch'))
            else
              for (final item in visible) _InventoryListingTile(item: item, languageCode: widget.languageCode, onEdit: () => _editListing(item), onToggle: () => _toggleListing(item), onArchive: () => _archiveListing(item)),
            if (_hasMore) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _loadingMore ? null : _loadMore,
                icon: _loadingMore
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.expand_more),
                label: Text(_loadingMore ? 'Loading…' : 'Load more listings'),
              ),
            ],
          ],
        ]),
      ),
    );
  }
}

class _InventoryCount extends StatelessWidget {
  const _InventoryCount({required this.label, required this.count});
  final String label;
  final int count;
  @override
  Widget build(BuildContext context) => Chip(
    avatar: const Icon(Icons.circle, size: 10),
    label: Text('$label: $count'),
    visualDensity: VisualDensity.compact,
  );
}

class _InventoryListingTile extends StatelessWidget {
  const _InventoryListingTile({required this.item, required this.languageCode, required this.onEdit, required this.onToggle, required this.onArchive});
  final Map<String, dynamic> item;
  final String languageCode;
  final VoidCallback onEdit, onToggle, onArchive;

  @override
  Widget build(BuildContext context) {
    final isActive = item['is_active'] == true;
    final featuredUntil = DateTime.tryParse('${item['featured_until'] ?? ''}');
    final isFeatured = featuredUntil != null && featuredUntil.isAfter(DateTime.now());
    final imageUrl = '${item['image_url'] ?? ''}';
    final price = int.tryParse('${item['price_tzs']}') ?? 0;
    final status = languageCode == 'ar'
        ? (isActive ? 'نشط' : 'متوقف')
        : languageCode == 'sw'
            ? (isActive ? 'Inatumika' : 'Imesimamishwa')
            : languageCode == 'fr'
                ? (isActive ? 'Active' : 'En pause')
                : (isActive ? 'Active' : 'Paused');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 54, height: 54,
          child: imageUrl.isEmpty
              ? const ColoredBox(color: Color(0xFFECECEC), child: Icon(Icons.image_not_supported_outlined))
              : Image.network(imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFECECEC), child: Icon(Icons.broken_image_outlined))),
        ),
      ),
      title: Text('${item['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${item['category'] ?? ''} • ${item['location'] ?? ''}\n$status${isFeatured ? ' • ${sellerAccountText(languageCode, 'featured')}' : ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
      isThreeLine: true,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(formatTzs(price), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        PopupMenuButton<String>(
          tooltip: 'Manage listing',
          onSelected: (value) {
            if (value == 'edit') onEdit();
            if (value == 'toggle') onToggle();
            if (value == 'archive') onArchive();
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit details')),
            PopupMenuItem(value: 'toggle', child: Text(isActive ? 'Pause listing' : 'Activate listing')),
            const PopupMenuItem(value: 'archive', child: Text('Hide from marketplace')),
          ],
        ),
      ]),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title, value;
  final IconData icon;
  final String? subtitle;
  const _MetricCard({required this.title, required this.value, required this.icon, this.subtitle});
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
    ),
  );
}

class _NoticeCard extends StatelessWidget {
  final IconData icon;
  final String text;
  const _NoticeCard({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.primaryContainer,
    child: Padding(padding: const EdgeInsets.all(14), child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Icon(icon), const SizedBox(width: 10), Expanded(child: Text(text))],
    )),
  );
}


/// Staff-only review interface. RLS and the review RPC enforce authorization.
class ProtectionCaseReviewPage extends StatefulWidget {
  const ProtectionCaseReviewPage({super.key});
  @override State<ProtectionCaseReviewPage> createState() => _ProtectionCaseReviewPageState();
}

class _ProtectionCaseReviewPageState extends State<ProtectionCaseReviewPage> {
  late Future<List<Map<String, dynamic>>> _cases;
  static const _active = ['open', 'under_review', 'waiting_for_buyer', 'waiting_for_seller'];
  @override void initState() { super.initState(); _cases = _loadCases(); }

  Future<List<Map<String, dynamic>>> _loadCases() async {
    final rows = await Supabase.instance.client.from('order_protection_cases')
      .select('id,order_id,reporter_id,category,description,status,created_at,decision,resolution_notes')
      .inFilter('status', _active).order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _review(Map<String, dynamic> item) async {
    var status = 'under_review';
    final decision = TextEditingController(text: '${item['decision'] ?? ''}');
    final notes = TextEditingController(text: '${item['resolution_notes'] ?? ''}');
    const statuses = ['under_review','waiting_for_buyer','waiting_for_seller','resolved_buyer','resolved_seller','closed_no_action'];
    final chosen = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialog) => AlertDialog(
        title: const Text('Review protection case'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(value: status, isExpanded: true,
            items: statuses.map((v) => DropdownMenuItem(value: v, child: Text(v.replaceAll('_', ' ')))).toList(),
            onChanged: (v) { if (v != null) setDialog(() => status = v); },
            decoration: const InputDecoration(labelText: 'Case status')),
          const SizedBox(height: 10),
          TextField(controller: decision, decoration: const InputDecoration(labelText: 'Decision (optional)')),
          const SizedBox(height: 10),
          TextField(controller: notes, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'Review notes (10+ characters to resolve)')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save review')),
        ],
      )));
    if (chosen != true || !mounted) { decision.dispose(); notes.dispose(); return; }
    try {
      await Supabase.instance.client.rpc('review_order_protection_case', params: {
        'p_case_id': item['id'], 'p_status': status,
        'p_decision': decision.text.trim().isEmpty ? null : decision.text.trim(),
        'p_resolution_notes': notes.text.trim().isEmpty ? null : notes.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case review saved.')));
      setState(() => _cases = _loadCases());
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save review: $error')));
    } finally { decision.dispose(); notes.dispose(); }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Protection case review'), actions: [
      IconButton(onPressed: () => setState(() => _cases = _loadCases()), icon: const Icon(Icons.refresh)),
    ]),
    body: FutureBuilder<List<Map<String, dynamic>>>(future: _cases, builder: (context, state) {
      if (state.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (state.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Unable to load cases. Confirm your support role and database migration.\n${state.error}', textAlign: TextAlign.center)));
      final rows = state.data ?? const [];
      if (rows.isEmpty) return const Center(child: Text('No open protection cases.'));
      return ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, index) {
        final item = rows[index];
        return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${item['category']}'.replaceAll('_', ' '), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4), Text('Order: ${item['order_id']}'), Text('Reporter: ${item['reporter_id']}'), Text('Status: ${item['status']}'),
          const SizedBox(height: 8), Text('${item['description']}'),
          const SizedBox(height: 8), Align(alignment: Alignment.centerRight, child: FilledButton(onPressed: () => _review(item), child: const Text('Review case'))),
        ])));
      });
    }),
  );
}


/// Staff-only return-request inbox. RLS and column grants remain authoritative.
class ReturnRequestReviewPage extends StatefulWidget {
  const ReturnRequestReviewPage({super.key});
  @override
  State<ReturnRequestReviewPage> createState() => _ReturnRequestReviewPageState();
}

class _ReturnRequestReviewPageState extends State<ReturnRequestReviewPage> {
  late Future<List<Map<String, dynamic>>> _requests;

  @override
  void initState() {
    super.initState();
    _requests = _loadRequests();
  }

  Future<List<Map<String, dynamic>>> _loadRequests() async {
    final rows = await Supabase.instance.client
        .from('buyer_order_return_requests')
        .select('id,order_id,buyer_id,reason,status,created_at')
        .inFilter('status', ['received', 'under_review', 'approved', 'declined'])
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  List<String> _allowedNextStatuses(String current) =>
      const ['under_review', 'approved', 'declined', 'closed']
          .where((next) => canTransitionReturnRequest(
                currentStatus: current,
                nextStatus: next,
              ))
          .toList(growable: false);

  Future<void> _review(Map<String, dynamic> item) async {
    final currentUser = Supabase.instance.client.auth.currentUser;
    if (currentUser == null) return;
    final currentStatus = (item['status'] ?? '').toString();
    final choices = _allowedNextStatuses(currentStatus);
    if (choices.isEmpty) return;
    var status = choices.first;
    final chosen = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const Text('Review return request'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Order: ${item['order_id']}'),
              const SizedBox(height: 8),
              Text('Buyer: ${item['buyer_id']}'),
              const SizedBox(height: 8),
              Text('Reason: ${item['reason']}'),
              const SizedBox(height: 8),
              Text('Current status: $currentStatus'),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: status,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Next status'),
                items: [
                  for (final value in choices)
                    DropdownMenuItem(value: value, child: Text(value.replaceAll('_', ' '))),
                ],
                onChanged: (value) {
                  if (value != null) setDialog(() => status = value);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save transition'),
            ),
          ],
        ),
      ),
    );
    if (chosen != true || !mounted) return;
    try {
      await Supabase.instance.client.rpc(
        'review_buyer_order_return_request',
        params: {
          'p_request_id': item['id'].toString(),
          'p_status': status,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Return request status updated.')),
      );
      setState(() => _requests = _loadRequests());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update return request: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Return request review'),
          actions: [
            IconButton(
              onPressed: () => setState(() => _requests = _loadRequests()),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _requests,
          builder: (context, state) {
            if (state.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Unable to load return requests. Confirm your support role and database migration.\n${state.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final rows = state.data ?? const [];
            if (rows.isEmpty) {
              return const Center(child: Text('No open return requests.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final item = rows[index];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Return request • ${item['status']}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text('Order: ${item['order_id']}'),
                        Text('Buyer: ${item['buyer_id']}'),
                        const SizedBox(height: 8),
                        Text('${item['reason']}'),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            onPressed: () => _review(item),
                            child: const Text('Review request'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      );
}


/// Shows the signed-in customer's seller-application decision from the server.
/// This page never grants seller privileges; only the approval trigger changes profiles.role.
class SellerApplicationStatusPage extends StatefulWidget {
  const SellerApplicationStatusPage({super.key, this.languageCode = 'en'});
  final String languageCode;
  @override
  State<SellerApplicationStatusPage> createState() => _SellerApplicationStatusPageState();
}

class _SellerApplicationStatusPageState extends State<SellerApplicationStatusPage> {
  late Future<Map<String, dynamic>?> _application;
  @override
  void initState() { super.initState(); _application = _load(); }

  Future<Map<String, dynamic>?> _load() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw StateError('Sign in to view your seller request.');
    final rows = await Supabase.instance.client.from('seller_applications')
        .select('business_name,status,admin_note,created_at,reviewed_at')
        .eq('user_id', user.id).order('created_at', ascending: false).limit(1);
    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(rows.first);
  }

  String _copy(String en, String sw, String fr, String ar) => switch (widget.languageCode) {
    'sw' => sw, 'fr' => fr, 'ar' => ar, _ => en,
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_copy('Seller request status','Hali ya ombi la muuzaji','État de la demande vendeur','حالة طلب البائع')), actions: [
      IconButton(onPressed: () => setState(() => _application = _load()), icon: const Icon(Icons.refresh)),
    ]),
    body: FutureBuilder<Map<String, dynamic>?>(
      future: _application,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (state.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(
          _copy('Could not load your request. Please try again.','Imeshindikana kupakia ombi lako. Jaribu tena.','Impossible de charger votre demande. Réessayez.','تعذر تحميل طلبك. حاول مرة أخرى.') + '\n${state.error}', textAlign: TextAlign.center)));
        final row = state.data;
        if (row == null) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(
          _copy('You have not submitted a seller request yet.','Bado hujatuma ombi la kuwa muuzaji.','Vous n’avez pas encore envoyé de demande vendeur.','لم تقدم طلب بائع بعد.'), textAlign: TextAlign.center)));
        final status = (row['status'] ?? 'pending').toString();
        final isApproved = status == 'approved';
        final isRejected = status == 'rejected';
        final title = isApproved
            ? _copy('Approved','Imeidhinishwa','Approuvée','تمت الموافقة')
            : isRejected
                ? _copy('Not approved','Haijaidhinishwa','Refusée','لم تتم الموافقة')
                : _copy('Awaiting review','Inasubiri ukaguzi','En attente de vérification','قيد المراجعة');
        final note = (row['admin_note'] ?? '').toString().trim();
        return ListView(padding: const EdgeInsets.all(20), children: [
          Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
            Icon(isApproved ? Icons.verified : isRejected ? Icons.info_outline : Icons.hourglass_top,
              size: 54, color: isApproved ? Colors.green : isRejected ? Colors.red : Colors.orange),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('${row['business_name'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
            if (note.isNotEmpty) ...[
              const SizedBox(height: 14),
              Align(alignment: Alignment.centerLeft, child: Text(
                _copy('Message from SokoLink','Ujumbe kutoka SokoLink','Message de SokoLink','رسالة من SokoLink'),
                style: const TextStyle(fontWeight: FontWeight.w700))),
              const SizedBox(height: 4), Text(note),
            ],
          ]))),
          const SizedBox(height: 12),
          Text(_copy(
            'Seller access is granted only after approval is recorded by SokoLink. Choosing a seller account type does not grant selling permissions.',
            'Ruhusa ya kuuza hutolewa baada ya SokoLink kurekodi idhini. Kuchagua aina ya akaunti ya muuzaji hakutoi ruhusa ya kuuza.',
            'L’accès vendeur est accordé uniquement après validation par SokoLink. Choisir le type de compte vendeur ne donne pas les autorisations.',
            'تُمنح صلاحية البيع بعد تسجيل موافقة SokoLink فقط. اختيار نوع حساب البائع لا يمنح صلاحيات البيع.')),
        ]);
      },
    ),
  );
}


/// Seller fulfillment queue. Each seller advances only their own order items.
class SellerOrdersPage extends StatefulWidget {
  const SellerOrdersPage({super.key});
  @override
  State<SellerOrdersPage> createState() => _SellerOrdersPageState();
}

class _SellerOrdersPageState extends State<SellerOrdersPage> {
  late Future<List<Map<String, dynamic>>> _orders;
  StreamSubscription<List<Map<String, dynamic>>>? _updates;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _orders = _load();
    _updates = Supabase.instance.client.from('orders')
        .stream(primaryKey: ['id']).listen((_) {
      if (mounted) setState(() => _orders = _load());
    }, onError: (Object error) {
      debugPrint('SokoLink seller order realtime unavailable: $error');
    });
  }

  @override
  void dispose() {
    _updates?.cancel();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw StateError('Sign in to manage seller orders.');
    final rows = await Supabase.instance.client.from('orders')
        .select('id,order_number,status,payment_status,total_tzs,created_at,order_items!inner(seller_id,product_name,quantity,line_total_tzs,fulfillment_status)')
        .eq('order_items.seller_id', user.id)
        .order('created_at', ascending: false).limit(100);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  String? _next(String status) => switch (status) {
    'pending' => 'confirmed',
    'confirmed' => 'preparing',
    'preparing' => 'out_for_delivery',
    _ => null,
  };

  String _label(String status) => switch (status) {
    'confirmed' => 'Confirm my items',
    'preparing' => 'Mark my items as preparing',
    'out_for_delivery' => 'Mark my items out for delivery',
    _ => status.replaceAll('_', ' '),
  };

  String _sellerStatus(List<dynamic> items) {
    final statuses = items.map((raw) =>
      (raw as Map)['fulfillment_status']?.toString() ?? 'pending').toSet();
    const rank = {'pending': 0, 'confirmed': 1, 'preparing': 2, 'out_for_delivery': 3};
    if (statuses.isEmpty) return 'pending';
    return statuses.reduce((a, b) =>
      (rank[a] ?? 0) <= (rank[b] ?? 0) ? a : b);
  }

  Future<void> _advance(Map<String, dynamic> order, String next) async {
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.rpc('seller_update_marketplace_order_status', params: {
        'p_order_id': order['id'].toString(),
        'p_new_status': next,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Your items were updated. The buyer sees the combined order progress.')));
      setState(() => _orders = _load());
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update your items: ${error.toString().replaceFirst('Exception: ', '')}')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Customer orders'), actions: [
      IconButton(onPressed: () => setState(() => _orders = _load()), icon: const Icon(Icons.refresh)),
    ]),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _orders,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (state.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(
          'Could not load orders. Confirm seller access and apply the order lifecycle migration.\\n${state.error}', textAlign: TextAlign.center)));
        final rows = state.data ?? const [];
        if (rows.isEmpty) return const Center(child: Text('No customer orders yet.'));
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final order = rows[index];
            final payment = (order['payment_status'] ?? 'pending').toString();
            final items = (order['order_items'] as List? ?? const []);
            final ownStatus = _sellerStatus(items);
            final next = _next(ownStatus);
            final itemText = items.map((raw) =>
              '${raw['product_name'] ?? 'Item'} × ${raw['quantity'] ?? 1}').join('\\n');
            return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Order #${order['order_number'] ?? order['id']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(itemText),
                const SizedBox(height: 6),
                Wrap(spacing: 8, children: [
                  Chip(label: Text('MY ITEMS: ${ownStatus.replaceAll('_', ' ').toUpperCase()}')),
                  Chip(label: Text('WHOLE ORDER: ${(order['status'] ?? 'pending').toString().replaceAll('_', ' ').toUpperCase()}')),
                  Chip(label: Text('PAYMENT: ${payment.toUpperCase()}')),
                ]),
                Text('Order total: ${formatTzs(order['total_tzs'])}'),
                if (next == null && ownStatus == 'out_for_delivery')
                  const Padding(padding: EdgeInsets.only(top: 8), child: Text('Your items are dispatched. The buyer confirms receipt after all sellers deliver.')),
                if (next != null) Align(alignment: Alignment.centerRight, child: FilledButton(
                  onPressed: _busy || payment != 'paid' ? null : () => _advance(order, next),
                  child: Text(_label(next)),
                )),
                if (next != null && payment != 'paid')
                  const Text('Fulfillment actions unlock after payment is verified.', style: TextStyle(fontSize: 12, color: Colors.deepOrange)),
              ],
            )));
          },
        );
      },
    ),
  );
}
