import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SellerOrderDetailsPage extends StatefulWidget {
  const SellerOrderDetailsPage({super.key, required this.row, required this.order, this.languageCode = 'en'});
  final Map<String, dynamic> row;
  final Map<String, dynamic> order;
  final String languageCode;
  @override State<SellerOrderDetailsPage> createState() => _SellerOrderDetailsPageState();
}

class _SellerOrderDetailsPageState extends State<SellerOrderDetailsPage> {
  bool busy = false;
  String copy(String en, String sw, String fr, String ar) => switch (widget.languageCode) {
    'sw' => sw, 'fr' => fr, 'ar' => ar, _ => en,
  };
  String value(dynamic v) => (v ?? '').toString().trim().isEmpty ? '—' : v.toString();

  Future<void> advance(String next) async {
    setState(() => busy = true);
    try {
      await Supabase.instance.client.rpc('seller_update_marketplace_order_status', params: {
        'p_order_id': widget.row['order_id'], 'p_new_status': next,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(copy('Order status updated.', 'Hali ya oda imesasishwa.', 'Statut mis à jour.', 'تم تحديث حالة الطلب.'))));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally { if (mounted) setState(() => busy = false); }
  }

  Widget detail(String label, dynamic val) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(flex: 2, child: Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant))),
      Expanded(flex: 3, child: Text(value(val), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
    ]),
  );

  @override Widget build(BuildContext context) {
    final order = widget.order, row = widget.row;
    final status = value(order['status']);
    final itemStatus = value(row['fulfillment_status']);
    final paid = (order['payment_status'] ?? '').toString().toLowerCase() == 'paid';
    final next = switch (itemStatus) {
      'pending' => 'confirmed', 'confirmed' => 'preparing', 'preparing' => 'out_for_delivery', _ => null,
    };
    final nextLabel = switch (next) {
      'confirmed' => copy('Confirm order', 'Thibitisha oda', 'Confirmer', 'تأكيد الطلب'),
      'preparing' => copy('Mark preparing', 'Inaandaliwa', 'En préparation', 'قيد التجهيز'),
      'out_for_delivery' => copy('Out for delivery', 'Imetumwa', 'En livraison', 'خرج للتوصيل'),
      _ => '',
    };
    return Scaffold(
      appBar: AppBar(title: Text(copy('Order details', 'Maelezo ya oda', 'Détails de la commande', 'تفاصيل الطلب'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(copy('ORDER', 'ODA', 'COMMANDE', 'الطلب'), style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 6),
          Text(value(order['order_number'] ?? row['order_id']), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          detail(copy('Order status', 'Hali ya oda', 'Statut', 'حالة الطلب'), status.replaceAll('_', ' ')),
          detail(copy('Payment', 'Malipo', 'Paiement', 'الدفع'), order['payment_status']),
          detail(copy('Item status', 'Hali ya bidhaa', 'Statut article', 'حالة المنتج'), itemStatus.replaceAll('_', ' ')),
        ]))),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(copy('ITEM DETAILS', 'BIDHAA', 'ARTICLE', 'تفاصيل المنتج'), style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 6),
          Text(value(row['product_name']), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          detail(copy('Quantity', 'Idadi', 'Quantité', 'الكمية'), row['quantity']),
          detail(copy('Unit price (TZS)', 'Bei (TZS)', 'Prix (TZS)', 'السعر (TZS)'), row['unit_price_tzs']),
          detail(copy('Line total (TZS)', 'Jumla (TZS)', 'Total (TZS)', 'الإجمالي (TZS)'), row['line_total_tzs']),
        ]))),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(copy('BUYER & DELIVERY', 'MNUNUZI NA ULETWAJI', 'ACHETEUR ET LIVRAISON', 'المشتري والتوصيل'), style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 6),
          detail(copy('Buyer', 'Mnunuzi', 'Acheteur', 'المشتري'), order['customer_name']),
          detail(copy('Delivery address', 'Anwani ya uwasilishaji', 'Adresse', 'عنوان التوصيل'), order['delivery_address']),
          if (order['created_at'] != null) detail(copy('Created', 'Tarehe', 'Créée', 'تاريخ الطلب'), order['created_at']),
        ]))),
        if (next != null && paid && !const ['cancelled', 'completed', 'returned', 'refunded'].contains(status))
          FilledButton.icon(onPressed: busy ? null : () => advance(next), icon: const Icon(Icons.check_circle_outline), label: Text(nextLabel)),
        if (busy) const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Text(copy('This page updates fulfillment only. It does not cancel orders or issue refunds.', 'Ukurasa huu hubadilisha usafirishaji pekee; haughairi oda wala kurejesha pesa.', 'Cette page modifie uniquement la livraison, sans annuler ni rembourser.', 'هذه الصفحة لتحديث التنفيذ فقط ولا تلغي الطلب أو ترد الأموال.'), style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
      ]),
    );
  }
}
