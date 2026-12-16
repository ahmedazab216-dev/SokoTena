import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _offerGreen = Color(0xFF1EB53A);
const _offerInk = Color(0xFF102544);

class BuyerProductOfferPage extends StatefulWidget {
  const BuyerProductOfferPage({super.key, this.productId});
  final String? productId;

  @override
  State<BuyerProductOfferPage> createState() => _BuyerProductOfferPageState();
}

class _BuyerProductOfferPageState extends State<BuyerProductOfferPage> {
  final _db = Supabase.instance.client;
  final _price = TextEditingController();
  final _message = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;
  Map<String, dynamic>? _product;
  List<Map<String, dynamic>> _offers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _price.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      setState(() { _loading = false; _error = 'Please sign in to view price offers.'; });
      return;
    }
    try {
      Map<String, dynamic>? product;
      if (widget.productId != null) {
        product = Map<String, dynamic>.from(await _db
            .from('products')
            .select('id,name,seller_id,price_tzs,price_amount,is_active')
            .eq('id', widget.productId!)
            .single());
      }
      final rows = await _db
          .from('buyer_product_offers')
          .select('id,product_id,buyer_id,seller_id,offer_price_tzs,buyer_message,seller_response,status,created_at,expires_at')
          .or('buyer_id.eq.${user.id},seller_id.eq.${user.id}')
          .order('created_at', ascending: false)
          .limit(100);
      if (!mounted) return;
      setState(() {
        _product = product;
        _offers = List<Map<String, dynamic>>.from(rows);
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'Price offers are temporarily unavailable. Please refresh.'; });
    }
  }

  Future<void> _submitOffer() async {
    final user = _db.auth.currentUser;
    final product = _product;
    if (user == null || product == null || _saving) return;
    final amount = int.tryParse(_price.text.trim().replaceAll(',', '').replaceAll(' ', ''));
    final currentPrice = int.tryParse((product['price_amount'] ?? product['price_tzs'] ?? '').toString()) ?? 0;
    if (product['seller_id'].toString() == user.id) {
      _notice('You cannot make an offer on your own listing.');
      return;
    }
    if (product['is_active'] != true || amount == null || amount <= 0 || amount >= currentPrice) {
      _notice('Enter a valid offer below the current listing price.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _db.from('buyer_product_offers').insert({
        'product_id': product['id'],
        'buyer_id': user.id,
        'seller_id': product['seller_id'],
        'offer_price_tzs': amount,
        'buyer_message': _message.text.trim(),
      });
      _price.clear();
      _message.clear();
      await _load();
      if (mounted) _notice('Your offer was sent to the seller.');
    } catch (e) {
      if (mounted) _notice('Offer not sent. You may already have a pending offer for this listing, or the listing is no longer available.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _respond(Map<String, dynamic> offer, String status) async {
    try {
      await _db.from('buyer_product_offers').update({
        'status': status,
        'seller_response': status == 'accepted' ? 'Seller accepted this price offer.' : 'Seller declined this price offer.',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', offer['id']).eq('status', 'pending');
      await _load();
      if (mounted) _notice(status == 'accepted' ? 'Offer accepted. Contact the buyer through SokoLink to agree on the next steps.' : 'Offer declined.');
    } catch (e) {
      if (mounted) _notice('Could not update this offer. It may have expired.');
    }
  }

  Future<void> _withdraw(Map<String, dynamic> offer) async {
    try {
      await _db.from('buyer_product_offers').update({
        'status': 'withdrawn',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', offer['id']).eq('status', 'pending');
      await _load();
      if (mounted) _notice('Pending offer withdrawn.');
    } catch (e) {
      if (mounted) _notice('Could not withdraw this offer. Please refresh and try again.');
    }
  }

  void _notice(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  String _money(dynamic value) {
    final digits = (value ?? 0).toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return 'TZS $out';
  }

  Widget _offerCard(Map<String, dynamic> row, String userId) {
    final isSeller = row['seller_id'].toString() == userId;
    final status = row['status'].toString();
    final expired = DateTime.tryParse((row['expires_at'] ?? '').toString())?.isBefore(DateTime.now()) ?? false;
    final pending = status == 'pending' && !expired;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(isSeller ? 'Offer received' : 'Offer sent',
                style: const TextStyle(fontWeight: FontWeight.w800, color: _offerInk))),
            Chip(label: Text(expired && status == 'pending' ? 'expired' : status.toUpperCase()),
              backgroundColor: status == 'accepted' ? const Color(0xFFE1F4E5) : null),
          ]),
          Text(_money(row['offer_price_tzs']), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _offerGreen)),
          if ((row['buyer_message'] ?? '').toString().isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(row['buyer_message'].toString())),
          if ((row['seller_response'] ?? '').toString().isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(row['seller_response'].toString(), style: const TextStyle(color: Colors.black54))),
          if (pending && isSeller) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => _respond(row, 'rejected'), child: const Text('Decline'))),
              const SizedBox(width: 8),
              Expanded(child: FilledButton(onPressed: () => _respond(row, 'accepted'), child: const Text('Accept price'))),
            ]),
          ] else if (pending && !isSeller)
            Align(alignment: Alignment.centerRight, child: TextButton.icon(
              onPressed: () => _withdraw(row),
              icon: const Icon(Icons.undo, size: 18),
              label: const Text('Withdraw offer'),
            )),
          if (status == 'accepted')
            const Text('Acceptance is not a payment or order. Agree on the order and delivery separately inside SokoLink.',
                style: TextStyle(fontSize: 12, color: Colors.black54)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userId = _db.auth.currentUser?.id ?? '';
    final product = _product;
    final isOwnListing = product != null && product['seller_id'].toString() == userId;
    return Scaffold(
      appBar: AppBar(title: Text(widget.productId == null ? 'My price offers' : 'Make an offer')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (product != null && !isOwnListing) Card(
                        child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(product['name'].toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _offerInk)),
                          const SizedBox(height: 5),
                          Text('Asking price: ${_money(product['price_amount'] ?? product['price_tzs'])}',
                              style: const TextStyle(color: _offerGreen, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 12),
                          TextField(controller: _price, keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Your offer (TZS)', prefixIcon: Icon(Icons.payments_outlined))),
                          const SizedBox(height: 8),
                          TextField(controller: _message, maxLength: 500, maxLines: 2,
                            decoration: const InputDecoration(labelText: 'Message to seller (optional)')),
                          SizedBox(width: double.infinity, child: FilledButton.icon(
                            onPressed: _saving ? null : _submitOffer,
                            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.local_offer_outlined),
                            label: const Text('Send price offer'),
                          )),
                          const Text('Your offer is private to you and the listing seller. It expires after 48 hours. No payment is taken when you send it.',
                              style: TextStyle(fontSize: 12, color: Colors.black54)),
                        ])),
                      ),
                      if (isOwnListing)
                        const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('This is your own listing. You can review incoming offers below.'))),
                      Padding(padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(widget.productId == null ? 'Your offers' : 'Offers for this listing',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _offerInk))),
                      ..._offers.where((row) => widget.productId == null || row['product_id'].toString() == widget.productId)
                          .map((row) => _offerCard(row, userId)),
                      if (_offers.where((row) => widget.productId == null || row['product_id'].toString() == widget.productId).isEmpty)
                        const Padding(padding: EdgeInsets.all(24), child: Text('No price offers yet.', textAlign: TextAlign.center)),
                    ],
                  ),
                ),
    );
  }
}
