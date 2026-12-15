import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'money_formatter.dart';

/// Seller-facing activity summary. Monetary figures are records only:
/// SokoLink does not hold, freeze, release, or transfer these funds.
class SellerAccountPage extends StatefulWidget {
  const SellerAccountPage({super.key});
  @override
  State<SellerAccountPage> createState() => _SellerAccountPageState();
}

class _SellerAccountPageState extends State<SellerAccountPage> {
  late Future<_SellerAccountSnapshot> _snapshot;
  @override
  void initState() { super.initState(); _snapshot = _load(); }

  Future<_SellerAccountSnapshot> _load() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) throw StateError('Please sign in to view your seller account.');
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
    var points = 0;
    var pointsAvailable = false;
    try {
      final ledger = await client.from('seller_points_ledger').select('points_delta').eq('seller_id', user.id);
      points = ledger.fold<int>(0, (sum, raw) {
        final row = Map<String, dynamic>.from(raw as Map);
        return sum + (int.tryParse('${row['points_delta']}') ?? 0);
      });
      pointsAvailable = true;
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
      openCases: openCases, casesAvailable: casesAvailable,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Seller account'), actions: [
      IconButton(tooltip: 'Refresh', onPressed: () => setState(() => _snapshot = _load()), icon: const Icon(Icons.refresh)),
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
          const _NoticeCard(icon: Icons.shield_outlined, text: 'These are marketplace records, not a stored-money account. SokoLink does not hold, freeze, release, or transfer money sent directly between users.'),
          const SizedBox(height: 14),
          _MetricCard(title: 'Pending order value', value: formatTzs(data.pendingOrderValue), icon: Icons.hourglass_top_rounded),
          _MetricCard(title: 'Recorded completed sales', value: formatTzs(data.completedSalesValue), icon: Icons.check_circle_outline, subtitle: '${data.completedSalesCount} completed seller item(s)'),
                    _MetricCard(title: 'Reward points', value: data.pointsAvailable ? '${data.points}' : 'Not active yet', icon: Icons.stars_outlined, subtitle: 'Non-cash points; no cash-out'),
          _MetricCard(title: 'Your open protection cases', value: data.casesAvailable ? '${data.openCases}' : 'Not active yet', icon: Icons.support_agent),
          const SizedBox(height: 12),
          const _NoticeCard(icon: Icons.info_outline, text: 'A buyer receipt confirmation updates the order record only. Payment verification and any external transfer are handled separately.'),
        ]);
      },
    ),
  );
}

class _SellerAccountSnapshot {
  final int pendingOrderValue, completedSalesValue, completedSalesCount, points, openCases;
  final bool pointsAvailable, casesAvailable;
  const _SellerAccountSnapshot({
    required this.pendingOrderValue, required this.completedSalesValue,
    required this.completedSalesCount,
    required this.points, required this.pointsAvailable,
    required this.openCases, required this.casesAvailable,
  });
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
