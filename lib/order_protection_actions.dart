import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Buyer-protection actions. This records acknowledgements and case reports;
/// it does not verify payments or hold, freeze, release, or refund funds.
class OrderProtectionActions extends StatefulWidget {
  final Map<String, dynamic> order;
  final String language;
  const OrderProtectionActions({super.key, required this.order, required this.language});

  @override
  State<OrderProtectionActions> createState() => _OrderProtectionActionsState();
}

class _OrderProtectionActionsState extends State<OrderProtectionActions> {
  static const _warningVersion = '2026-12-16-v1';
  bool _busy = false;
  bool _acknowledged = false;
  bool _receiptConfirmed = false;
  bool _loadingSavedState = true;

  @override
  void initState() {
    super.initState();
    _loadSavedState();
  }

  Future<void> _loadSavedState() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    final orderId = widget.order['id']?.toString();
    if (user == null || orderId == null) {
      if (mounted) setState(() => _loadingSavedState = false);
      return;
    }
    var acknowledged = false;
    var receiptConfirmed = false;
    try {
      final row = await client.from('payment_warning_acknowledgements')
          .select('id').eq('order_id', orderId).eq('user_id', user.id)
          .eq('warning_version', _warningVersion).maybeSingle();
      acknowledged = row != null;
    } catch (_) {}
    if (_isBuyer) {
      try {
        final row = await client.from('order_receipt_confirmations')
            .select('id').eq('order_id', orderId).eq('buyer_id', user.id)
            .maybeSingle();
        receiptConfirmed = row != null;
      } catch (_) {}
    }
    if (mounted) setState(() {
      _acknowledged = acknowledged;
      _receiptConfirmed = receiptConfirmed;
      _loadingSavedState = false;
    });
  }

  String _copy(String en, String sw, String fr, String ar) => switch (widget.language) {
    'sw' => sw, 'fr' => fr, 'ar' => ar, _ => en,
  };

  String get _warning => _copy(
    'For your protection: We recommend keeping communication and payment within the payment methods officially supported in SokoLink. Avoid sending money outside the app. If you and the other party choose to complete payment outside SokoLink, that is your decision; however, SokoLink may not be able to verify the payment, recover the money, or provide transaction protection for an off-platform payment.',
    'Kwa usalama wako: Tunapendekeza mawasiliano na malipo yafanyike kupitia njia zinazoungwa mkono rasmi na SokoLink. Epuka kutuma pesa nje ya programu. Ukiamua kufanya malipo nje ya SokoLink, huo ni uamuzi wako; hata hivyo, SokoLink huenda isiweze kuthibitisha malipo, kurejesha pesa au kutoa ulinzi wa muamala huo.',
    'Pour votre protection : nous recommandons de communiquer et de payer via les moyens officiellement pris en charge par SokoLink. Évitez les paiements hors application. Si vous choisissez cette option, SokoLink pourrait ne pas pouvoir vérifier le paiement, récupérer l’argent ou protéger cette transaction.',
    'لحمايتك: ننصحك بإتمام التواصل والدفع عبر الطرق المعتمدة رسميًا داخل SokoLink، وتجنب تحويل الأموال خارج التطبيق. إذا اخترت أنت والطرف الآخر الدفع خارجه، فهذا قراركما؛ لكن قد لا يتمكن SokoLink من التحقق من الدفع أو استرداد الأموال أو توفير حماية لهذه المعاملة.'
  );

  bool get _isBuyer => Supabase.instance.client.auth.currentUser?.id == widget.order['customer_id'];
  bool get _isSeller => (widget.order['order_items'] as List? ?? const []).any((raw) =>
    raw is Map && raw['seller_id']?.toString() == Supabase.instance.client.auth.currentUser?.id);
  bool get _isParticipant => _isBuyer || _isSeller;
  bool get _canConfirm => _isBuyer && const ['out_for_delivery', 'completed'].contains(widget.order['status']);

  Future<void> _acknowledge() async {
    final user = Supabase.instance.client.auth.currentUser;
    final orderId = widget.order['id']?.toString();
    if (user == null || orderId == null) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.from('payment_warning_acknowledgements').upsert({
        'order_id': orderId, 'user_id': user.id, 'warning_version': _warningVersion,
      }, onConflict: 'order_id,user_id,warning_version', ignoreDuplicates: true);
      if (mounted) setState(() => _acknowledged = true);
    } catch (error) {
      _message(_copy('Could not save your acknowledgement. Please try again.',
        'Imeshindikana kuhifadhi uthibitisho wako. Tafadhali jaribu tena.',
        'Impossible d’enregistrer votre confirmation. Réessayez.',
        'تعذر حفظ إقرارك. يُرجى المحاولة مرة أخرى.'));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _confirmReceipt() async {
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.rpc('confirm_marketplace_order_receipt',
        params: {'p_order_id': widget.order['id'].toString()});
      if (mounted) {
        setState(() => _receiptConfirmed = true);
        _message(_copy('Receipt confirmation was recorded. This does not verify or transfer payment.',
          'Uthibitisho wa kupokea bidhaa umehifadhiwa. Huu si uthibitisho wala uhamisho wa malipo.',
          'La confirmation de réception a été enregistrée. Elle ne vérifie ni ne transfère le paiement.',
          'تم تسجيل تأكيد الاستلام. هذا لا يعني التحقق من الدفع أو تحويله.'));
      }
    } catch (error) {
      _message(error.toString().replaceFirst('Exception: ', ''));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _openCase() async {
    const categories = ['item_not_received', 'item_not_as_described', 'item_damaged', 'payment_disagreement', 'other'];
    final labels = {
      'item_not_received': _copy('Item not received','Bidhaa haijapokelewa','Article non reçu','لم أستلم المنتج'),
      'item_not_as_described': _copy('Item differs from description','Bidhaa haitoshi maelezo','Article non conforme','المنتج لا يطابق الوصف'),
      'item_damaged': _copy('Item arrived damaged','Bidhaa imeharibika','Article endommagé','المنتج تالف'),
      'payment_disagreement': _copy('Payment disagreement','Kutokubaliana kuhusu malipo','Désaccord de paiement','خلاف بشأن الدفع'),
      'other': _copy('Other problem','Tatizo lingine','Autre problème','مشكلة أخرى'),
    };
    var category = categories.first;
    final details = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final submit = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialog) => AlertDialog(
        title: Text(_copy('Report an order problem','Ripoti tatizo la agizo','Signaler un problème','الإبلاغ عن مشكلة في الطلب')),
        content: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(value: category, isExpanded: true,
            items: categories.map((c) => DropdownMenuItem(value: c, child: Text(labels[c]!))).toList(),
            onChanged: (v) { if (v != null) setDialog(() => category = v); }),
          const SizedBox(height: 12),
          TextFormField(controller: details, minLines: 3, maxLines: 5, maxLength: 4000,
            decoration: InputDecoration(labelText: _copy('Describe the problem (at least 10 characters)','Eleza tatizo (angalau herufi 10)','Décrivez le problème (10 caractères minimum)','اشرح المشكلة (10 أحرف على الأقل)')),
            validator: (v) => (v ?? '').trim().length < 10 ? _copy('Please add more detail.','Tafadhali ongeza maelezo.','Ajoutez plus de détails.','يرجى إضافة تفاصيل أكثر.') : null),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_copy('Cancel','Ghairi','Annuler','إلغاء'))),
          FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); },
            child: Text(_copy('Submit report','Tuma ripoti','Envoyer','إرسال'))),
        ],
      ),
    ));
    if (submit != true || !mounted) { details.dispose(); return; }
    final user = Supabase.instance.client.auth.currentUser;
    try {
      if (user == null) throw StateError('Sign in required');
      await Supabase.instance.client.from('order_protection_cases').insert({
        'order_id': widget.order['id'], 'reporter_id': user.id,
        'category': category, 'description': details.text.trim(),
      });
      _message(_copy('Your order-protection report was submitted.',
        'Ripoti yako ya ulinzi wa agizo imetumwa.',
        'Votre signalement a été envoyé.',
        'تم إرسال بلاغ حماية الطلب.'));
    } catch (error) {
      _message(_copy('Could not submit the report. Please try again.',
        'Imeshindikana kutuma ripoti. Tafadhali jaribu tena.',
        'Impossible d’envoyer le signalement. Réessayez.',
        'تعذر إرسال البلاغ. يُرجى المحاولة مرة أخرى.'));
    } finally { details.dispose(); }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    if (!_isParticipant) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(top: 18),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_copy('Buyer protection','Ulinzi wa mnunuzi','Protection de l’acheteur','حماية المشتري'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text(_warning),
          const SizedBox(height: 10),
          if (_loadingSavedState) const LinearProgressIndicator(),
          if (!_loadingSavedState && !_acknowledged) OutlinedButton.icon(
            onPressed: _busy ? null : _acknowledge,
            icon: const Icon(Icons.verified_user_outlined),
            label: Text(_copy('I understand this payment warning','Nimeelewa onyo hili la malipo','Je comprends cet avertissement','أقر بفهم تحذير الدفع')),
          ),
          if (!_loadingSavedState && _acknowledged) Text(_copy('Warning acknowledgement saved','Uthibitisho wa onyo umehifadhiwa','Confirmation enregistrée','تم حفظ الإقرار')),
          if (!_loadingSavedState && _canConfirm && !_receiptConfirmed) ...[
            const SizedBox(height: 8),
            FilledButton.icon(onPressed: _busy ? null : _confirmReceipt,
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(_copy('Confirm item received','Thibitisha kupokea bidhaa','Confirmer la réception','تأكيد استلام المنتج'))),
          ],
          if (!_loadingSavedState && _receiptConfirmed) Text(_copy('Receipt confirmation recorded','Uthibitisho wa kupokea umehifadhiwa','Réception confirmée','تم تسجيل تأكيد الاستلام')),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _busy ? null : _openCase,
            icon: const Icon(Icons.report_problem_outlined),
            label: Text(_copy('Report a problem with this order','Ripoti tatizo la agizo hili','Signaler un problème sur cette commande','الإبلاغ عن مشكلة في هذا الطلب'))),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
          const SizedBox(height: 6),
          Text(_copy('SokoLink records reports and receipt confirmations. It does not hold, freeze, release, or refund money.',
            'SokoLink huhifadhi ripoti na uthibitisho wa kupokea. Haihifadhi, haigandishi, haitoi wala kurejesha pesa.',
            'SokoLink enregistre les signalements et réceptions. Il ne détient, ne bloque, ne libère ni ne rembourse les fonds.',
            'يسجل SokoLink البلاغات وتأكيدات الاستلام، لكنه لا يحتفظ بالأموال أو يجمدها أو يحررها أو يردها.'),
            style: Theme.of(context).textTheme.bodySmall),
        ],
      )),
    );
  }
}
