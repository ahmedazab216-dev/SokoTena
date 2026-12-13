/// Consistent integer currency formatting for all SokoLink money surfaces.
/// Accepts numeric values or numeric strings (with optional grouping commas).
String formatMoney(dynamic value) {
  final raw = value?.toString().replaceAll(',', '').trim() ?? '';
  final amount = int.tryParse(raw) ?? 0;
  return amount.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => ',',
  );
}

String formatTzs(dynamic value) => 'TZS ${formatMoney(value)}';
