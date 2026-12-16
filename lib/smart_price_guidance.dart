import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Uses recent active listings in the same Tanzania category to estimate a
/// sensible asking-price range. It is guidance, not an appraisal or guarantee.
Future<int?> showSmartPriceSuggestion(
  BuildContext context, {
  required String category,
  required String itemName,
  required String condition,
}) async {
  final query = itemName.trim().toLowerCase();
  if (query.length < 2) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Enter the item name first so we can find comparable listings.')),
    );
    return null;
  }

  try {
    final raw = await Supabase.instance.client
        .from('products')
        .select('name,price_tzs,condition')
        .eq('category', category)
        .eq('is_active', true)
        .eq('country_code', 'TZ')
        .gt('price_tzs', 0)
        .limit(150);

    final terms = query.split(RegExp(r'\s+')).where((t) => t.length > 2).toSet();
    final prices = <int>[];
    for (final row in raw) {
      final name = (row['name'] ?? '').toString().toLowerCase();
      final overlap = terms.isEmpty || terms.any(name.contains);
      if (!overlap) continue;
      final value = int.tryParse((row['price_tzs'] ?? '').toString());
      if (value == null || value <= 0 || value > 1000000000) continue;
      prices.add(value);
    }

    if (!context.mounted) return null;
    if (prices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There are not enough similar active listings yet. You can set your own price.')),
      );
      return null;
    }

    prices.sort();
    final median = prices.length.isOdd
        ? prices[prices.length ~/ 2]
        : ((prices[prices.length ~/ 2 - 1] + prices[prices.length ~/ 2]) / 2).round();
    final conditionFactor = switch (condition) {
      'New' || 'Used - Like new' => 1.08,
      'Used - Excellent condition' => 1.0,
      'Used - Fair condition' => .82,
      'Needs repair' => .60,
      _ => .92,
    };
    final suggested = ((median * conditionFactor / 1000).round() * 1000).clamp(1000, 1000000000);
    final low = ((prices.first / 1000).floor() * 1000);
    final high = ((prices.last / 1000).ceil() * 1000);

    return showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(children: [
          Icon(Icons.insights_rounded, color: Color(0xFF1EB53A)),
          SizedBox(width: 8),
          Expanded(child: Text('Smart price guidance')),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Based on ${prices.length} similar active Tanzania listing(s) in $category.'),
          const SizedBox(height: 14),
          Text('Suggested asking price', style: Theme.of(context).textTheme.labelLarge),
          Text('TZS ${suggested.toString().replaceAllMapped(RegExp(r'\\B(?=(\\d{3})+(?!\\d))'), (m) => ',')}',
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: Color(0xFF0B5D1E))),
          const SizedBox(height: 8),
          Text('Observed range: TZS $low – $high'),
          const SizedBox(height: 12),
          const Text('This estimate uses listing prices, not confirmed sale prices. Check the item condition and local demand before choosing.',
            style: TextStyle(fontSize: 12, color: Colors.black54)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Keep my price')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, suggested), child: const Text('Use suggested price')),
        ],
      ),
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Price guidance is temporarily unavailable: $error')),
      );
    }
    return null;
  }
}
