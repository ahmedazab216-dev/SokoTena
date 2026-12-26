import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Customer-facing catalogue. This is deliberately separate from Home and
/// from the seller-only My Shop management screen.
class ShopCatalogPage extends StatefulWidget {
  const ShopCatalogPage({
    super.key,
    required this.onOpenListing,
    this.languageCode = 'en',
  });

  final ValueChanged<String> onOpenListing;
  final String languageCode;

  @override
  State<ShopCatalogPage> createState() => _ShopCatalogPageState();
}

class _ShopCatalogPageState extends State<ShopCatalogPage> {
  static const int _pageSize = 30;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>> _products = [];
  List<String> _categories = [];
  String _query = '';
  String _category = '';
  String _categorySlug = '';
  List<Map<String, dynamic>> _taxonomyRows = [];
  String _sort = 'newest';
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

  String _text(String en, String sw, String ar) => switch (widget.languageCode) {
    'sw' => sw,
    'ar' => ar,
    _ => en,
  };

  @override
  void initState() {
    super.initState();
    _loadProducts(reset: true);
    _loadTaxonomy();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _taxonomyLabel(Map<String, dynamic> row) {
    final translations = row['name_translations'] is Map
        ? Map<String, dynamic>.from(row['name_translations'] as Map)
        : <String, dynamic>{};
    return (translations[widget.languageCode] ?? translations['en'] ?? row['slug']).toString();
  }

  Future<void> _loadTaxonomy() async {
    try {
      final rows = await Supabase.instance.client
          .from('marketplace_categories')
          .select('id,slug,parent_id,name_translations,sort_order')
          .eq('is_active', true)
          .order('sort_order');
      if (!mounted) return;
      setState(() => _taxonomyRows = rows
          .map<Map<String, dynamic>>((row) => Map<String, dynamic>.from(row))
          .toList());
    } catch (_) {
      // Product browsing remains available if taxonomy loading is temporarily unavailable.
    }
  }

  void _selectTaxonomyCategory(Map<String, dynamic> row) {
    setState(() {
      _categorySlug = row['slug'].toString();
      _category = _taxonomyLabel(row);
    });
    Navigator.of(context).pop();
    _loadProducts(reset: true);
  }

  Widget _taxonomyDrawerEntry(Map<String, dynamic> row, {int depth = 0}) {
    final id = row['id'].toString();
    final children = _taxonomyRows
        .where((candidate) => candidate['parent_id']?.toString() == id)
        .toList();
    final label = _taxonomyLabel(row);
    if (children.isEmpty) {
      return ListTile(
        dense: true,
        contentPadding: EdgeInsetsDirectional.only(start: 20.0 + depth * 12, end: 12),
        title: Text(label, style: const TextStyle(fontSize: 13)),
        selected: _categorySlug == row['slug'].toString(),
        onTap: () => _selectTaxonomyCategory(row),
      );
    }
    return ExpansionTile(
      key: PageStorageKey<String>('taxonomy_' + row['slug'].toString()),
      tilePadding: EdgeInsetsDirectional.only(start: 14.0 + depth * 8, end: 12),
      title: Text(label, style: TextStyle(fontWeight: depth == 0 ? FontWeight.w800 : FontWeight.w600)),
      children: [
        ListTile(
          dense: true,
          contentPadding: EdgeInsetsDirectional.only(start: 28.0 + depth * 12, end: 12),
          title: Text('All ' + label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          selected: _categorySlug == row['slug'].toString(),
          onTap: () => _selectTaxonomyCategory(row),
        ),
        ...children.map((child) => _taxonomyDrawerEntry(child, depth: depth + 1)),
      ],
    );
  }

  Future<void> _loadProducts({bool reset = false}) async {
    if (_loadingMore || (!reset && !_hasMore)) return;
    if (mounted) {
      setState(() {
        if (reset) {
          _loading = true;
          _error = null;
          _products = [];
          _hasMore = true;
        } else {
          _loadingMore = true;
        }
      });
    }
    try {
      final start = reset ? 0 : _products.length;
      dynamic request = Supabase.instance.client
          .from('marketplace_products')
          .select('id,name,category,price_amount,price_currency,country_code,location,image_url,image_urls,condition,created_at')
          .eq('is_active', true)
          .eq('country_code', 'TZ')
          .eq('price_currency', 'TZS');
      if (_categorySlug.isNotEmpty) {
        request = request.contains('category_path', [_categorySlug]);
      } else if (_category.isNotEmpty) {
        request = request.eq('category', _category);
      }
      if (_query.isNotEmpty) {
        final escaped = _query.replaceAll(',', ' ').trim();
        request = request.or('name.ilike.%$escaped%,description.ilike.%$escaped%');
      }
      request = switch (_sort) {
        'price_low' => request.order('price_amount', ascending: true),
        'price_high' => request.order('price_amount', ascending: false),
        _ => request.order('created_at', ascending: false),
      };
      final rows = await request
          .order('id', ascending: false)
          .range(start, start + _pageSize - 1);
      final page = rows.map<Map<String, dynamic>>(
        (row) => Map<String, dynamic>.from(row),
      ).toList();
      if (!mounted) return;
      final combined = reset ? page : [..._products, ...page];
      final categories = <String>{
        ..._categories,
        ...combined.map((row) => (row['category'] ?? '').toString().trim()),
      }..removeWhere((value) => value.isEmpty);
      setState(() {
        _products = combined;
        _categories = categories.toList()..sort();
        _hasMore = page.length == _pageSize;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  String _formatPrice(dynamic raw) {
    final value = raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0;
    final digits = value.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return 'TZS $out';
  }

  Widget _productCard(Map<String, dynamic> product) {
    final images = product['image_urls'] is List
        ? List<dynamic>.from(product['image_urls'] as List)
        : const <dynamic>[];
    final image = images.isNotEmpty
        ? images.first.toString()
        : (product['image_url'] ?? '').toString();
    final name = (product['name'] ?? '').toString();
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => widget.onOpenListing(product['id'].toString()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: image.isEmpty
                  ? const ColoredBox(
                      color: Color(0xFFEAF0EA),
                      child: Icon(Icons.image_not_supported_outlined, size: 38),
                    )
                  : Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(
                        color: Color(0xFFEAF0EA),
                        child: Icon(Icons.broken_image_outlined, size: 38),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  const SizedBox(height: 5),
                  Text(_formatPrice(product['price_amount']),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF16852A), fontWeight: FontWeight.w900, fontSize: 13)),
                  const SizedBox(height: 3),
                  Text((product['location'] ?? '').toString(),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall),
                  if ((product['condition'] ?? '').toString().isNotEmpty)
                    Text(product['condition'].toString(),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roots = _taxonomyRows.where((row) => row['parent_id'] == null).toList();

    return Scaffold(
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                child: Text(
                  _text('Browse categories', 'Vinjari makundi', 'تصفح الأقسام'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.grid_view_rounded),
                title: Text(_text('All products', 'Bidhaa zote', 'كل المنتجات')),
                selected: _categorySlug.isEmpty && _category.isEmpty,
                onTap: () {
                  setState(() { _categorySlug = ''; _category = ''; });
                  Navigator.of(context).pop();
                  _loadProducts(reset: true);
                },
              ),
              const Divider(height: 1),
              ...roots.map((row) => _taxonomyDrawerEntry(row)),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: Text(_text('Shop', 'Duka', 'المتجر')),
        actions: [
          IconButton(
            tooltip: _text('Refresh products', 'Sasisha bidhaa', 'تحديث المنتجات'),
            onPressed: _loading ? null : () => _loadProducts(reset: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (value) {
                      _query = value.trim();
                      _loadProducts(reset: true);
                    },
                    decoration: InputDecoration(
                      hintText: _text('Search all products...', 'Tafuta bidhaa zote...', 'ابحث في كل المنتجات...'),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: _text('Search', 'Tafuta', 'بحث'),
                        onPressed: () {
                          _query = _searchController.text.trim();
                          _loadProducts(reset: true);
                        },
                        icon: const Icon(Icons.arrow_forward),
                      ),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: _text('Sort products', 'Panga bidhaa', 'ترتيب المنتجات'),
                  initialValue: _sort,
                  onSelected: (value) {
                    setState(() => _sort = value);
                    _loadProducts(reset: true);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'newest', child: Text(_text('Newest', 'Mpya zaidi', 'الأحدث'))),
                    PopupMenuItem(value: 'price_low', child: Text(_text('Lowest price', 'Bei ya chini', 'الأقل سعراً'))),
                    PopupMenuItem(value: 'price_high', child: Text(_text('Highest price', 'Bei ya juu', 'الأعلى سعراً'))),
                  ],
                  child: const CircleAvatar(
                    backgroundColor: Color(0xFFE8F5E9),
                    child: Icon(Icons.tune, color: Color(0xFF0B5D1E)),
                  ),
                ),
              ],
            ),
          ),
          if (_categories.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _categoryChip('', _text('All products', 'Bidhaa zote', 'كل المنتجات')),
                  ..._categories.map((value) => _categoryChip(value, value)),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _products.isEmpty
                    ? Center(child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.cloud_off_outlined, size: 42),
                          const SizedBox(height: 10),
                          Text(_text('Could not load the shop right now.', 'Duka halipatikani kwa sasa.', 'تعذر تحميل المتجر حالياً.'), textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(onPressed: () => _loadProducts(reset: true), icon: const Icon(Icons.refresh), label: Text(_text('Try again', 'Jaribu tena', 'حاول مرة أخرى'))),
                        ]),
                      ))
                    : RefreshIndicator(
                        onRefresh: () => _loadProducts(reset: true),
                        child: CustomScrollView(
                          controller: _scrollController,
                          slivers: [
                            if (_products.isEmpty)
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: Center(child: Text(_text('No active products are listed yet.', 'Bado hakuna bidhaa zinazopatikana.', 'لا توجد منتجات معروضة حالياً.'))),
                              )
                            else
                              SliverPadding(
                                padding: const EdgeInsets.all(12),
                                sliver: SliverGrid(
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 10,
                                    crossAxisSpacing: 10,
                                    childAspectRatio: .69,
                                  ),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) => _productCard(_products[index]),
                                    childCount: _products.length,
                                  ),
                                ),
                              ),
                            if (_error != null)
                              SliverToBoxAdapter(child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(_text('Some products could not be loaded.', 'Baadhi ya bidhaa hazikuweza kupakiwa.', 'تعذر تحميل بعض المنتجات.'), textAlign: TextAlign.center),
                              )),
                            if (_hasMore)
                              SliverToBoxAdapter(child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                                child: Center(child: FilledButton.tonal(
                                  onPressed: _loadingMore ? null : () => _loadProducts(),
                                  child: _loadingMore
                                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                      : Text(_text('Load more products', 'Pakia bidhaa zaidi', 'تحميل منتجات أخرى')),
                                )),
                              )),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip(String value, String label) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: _category == value,
      onSelected: (_) {
        setState(() { _category = value; _categorySlug = ''; });
        _loadProducts(reset: true);
      },
    ),
  );
}
