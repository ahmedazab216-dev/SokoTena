import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'order_cancellation_rules.dart';

/// Buyer actions for cancelling an eligible order or requesting a return.
/// Cancellation is a status change only; it never initiates a payment refund.
class OrderCancellationActions extends StatefulWidget {
  final Map<String, dynamic> order;
  final String language;
  const OrderCancellationActions({super.key, required this.order, required this.language});

  @override
  State<OrderCancellationActions> createState() => _OrderCancellationActionsState();
}

class _OrderCancellationActionsState extends State<OrderCancellationActions> {
  bool _busy = false;
  String _copy(String en, String sw, String fr, String ar) => switch (widget.language) {
    'sw' => sw, 'fr' => fr, 'ar' => ar, _ => en,
  };
  bool get _isBuyer => Supabase.instance.client.auth.currentUser?.id == widget.order['customer_id'];
  String get _status => (widget.order['status'] ?? '').toString();
  // The database RPC remains authoritative; these rules only control UI visibility.
  bool get _canCancel => isBuyerOrderCancellationEligible(
    status: _status,
    paymentStatus: (widget.order['payment_status'] ?? '').toString(),
  );
  bool get _canRequestReturn => isBuyerOrderReturnEligible(_status);

  Future<void> _cancelOrder() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_copy('Cancel this order?','Ghairi agizo hili?','Annuler cette commande ?','هل تريد إلغاء هذا الطلب؟')),
        content: Text(_copy(
          'This will cancel the order if it is still eligible. It does not automatically refund any payment. If payment was already verified, contact support.',
          'Agizo litaghairiwa ikiwa bado linaruhusiwa. Hii hairudishi malipo kiotomatiki. Ikiwa malipo yamethibitishwa, wasiliana na usaidizi.',
          'La commande sera annulée si elle est encore éligible. Aucun paiement ne sera remboursé automatiquement. Si le paiement est vérifié, contactez le support.',
          'سيتم إلغاء الطلب إذا كان لا يزال مؤهلًا. هذا لا يعني رد أي مبلغ تلقائيًا. إذا تم التحقق من الدفع، تواصل مع الدعم.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_copy('Keep order','الاحتفاظ بالطلب','Garder','الاحتفاظ بالطلب'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(_copy('Confirm cancellation','تأكيد الإلغاء','Confirmer','تأكيد الإلغاء'))),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.rpc('buyer_cancel_marketplace_order',
        params: {'p_order_id': widget.order['id'].toString()});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_copy(
        'Your order has been cancelled. This is not a payment refund.',
        'Agizo lako limeghairiwa. Huu si urejeshaji wa malipo.',
        'Votre commande a été annulée. Il ne s’agit pas d’un remboursement.',
        'تم إلغاء طلبك. هذا لا يعني رد المبلغ.'))));
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        error.toString().replaceFirst('Exception: ', '').replaceFirst('PostgrestException(message: ', ''))));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _requestReturn() async {
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final submit = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(_copy('Request a return','Omba kurejesha bidhaa','Demander un retour','طلب إرجاع المنتج')),
      content: Form(key: formKey, child: TextFormField(
        controller: reason, minLines: 3, maxLines: 5, maxLength: 1500,
        decoration: InputDecoration(labelText: _copy('Explain why you want to return the item','Eleza sababu ya kurudisha bidhaa','Expliquez la raison du retour','اشرح سبب رغبتك في إرجاع المنتج')),
        validator: (value) => (value ?? '').trim().length < 10 ? _copy('Please provide at least 10 characters','Tafadhali andika angalau herufi 10','Veuillez saisir au moins 10 caractères','يرجى كتابة 10 أحرف على الأقل') : null,
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_copy('Back','Rudi','Retour','رجوع'))),
        FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: Text(_copy('Send request','Tuma ombi','Envoyer','إرسال الطلب'))),
      ],
    ));
    if (submit != true || !mounted) { reason.dispose(); return; }
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.rpc('buyer_request_order_return', params: {
        'p_order_id': widget.order['id'].toString(),
        'p_reason': reason.text.trim(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_copy(
        'Return request sent to SokoLink support for review.',
        'Ombi la kurejesha bidhaa limetumwa kwa usaidizi wa SokoLink.',
        'La demande de retour a été envoyée au support SokoLink.',
        'تم إرسال طلب الإرجاع إلى دعم SokoLink للمراجعة.'))));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    } finally { reason.dispose(); if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isBuyer || widget.order['id'] == null) return const SizedBox.shrink();
    final terminal = const ['cancelled', 'returned', 'refunded'].contains(_status);
    final cancelUnavailable = _status == 'pending' || _status == 'confirmed'
        ? _copy(
            'Cancellation is unavailable because payment has already been submitted or verified. Contact SokoLink support before taking further action.',
            'Kughairi hakupatikani kwa sababu malipo tayari yametumwa au kuthibitishwa. Wasiliana na usaidizi wa SokoLink.',
            'L’annulation est indisponible car le paiement a déjà été soumis ou vérifié. Contactez le support SokoLink.',
            'الإلغاء غير متاح لأن الدفع تم إرساله أو التحقق منه بالفعل. تواصل مع دعم SokoLink.')
        : _copy(
            'This order has moved beyond the cancellation stage. Contact SokoLink support if you need help.',
            'Agizo limevuka hatua ya kughairiwa. Wasiliana na usaidizi wa SokoLink.',
            'Cette commande a dépassé le stade d’annulation. Contactez le support SokoLink.',
            'تجاوز الطلب مرحلة الإلغاء. تواصل مع دعم SokoLink إذا كنت بحاجة للمساعدة.');
    return Card(
      margin: const EdgeInsets.only(top: 14),
      child: Padding(padding: const EdgeInsets.all(14), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_canCancel) OutlinedButton.icon(
            onPressed: _busy ? null : _cancelOrder,
            icon: const Icon(Icons.cancel_outlined, color: Colors.red),
            label: Text(_copy('Cancel order','Ghairi agizo','Annuler la commande','إلغاء الطلب'), style: const TextStyle(color: Colors.red)),
          ) else if (!terminal && !_canRequestReturn)
            OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.info_outline),
              label: Text(_copy('Cancellation unavailable','Kughairi hakupatikani','Annulation indisponible','الإلغاء غير متاح')),
            ),
          if (_canRequestReturn) OutlinedButton.icon(
            onPressed: _busy ? null : _requestReturn,
            icon: const Icon(Icons.assignment_return_outlined),
            label: Text(_copy('Request item return','Omba kurejesha bidhaa','Demander un retour','طلب إرجاع المنتج')),
          ),
          if (terminal) Text(_copy(
            'This order is already closed.',
            'Agizo hili limefungwa tayari.',
            'Cette commande est déjà clôturée.',
            'هذا الطلب مغلق بالفعل.')),
          if (!_canCancel && !_canRequestReturn && !terminal)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(cancelUnavailable,
              style: Theme.of(context).textTheme.bodySmall)),
          if (_busy) const LinearProgressIndicator(),
          Text(_copy(
            'Return requests are reviewed by support. Cancellation does not automatically issue a refund.',
            'Maombi ya kurejesha bidhaa hukaguliwa na usaidizi. Kughairi hakurejeshi pesa kiotomatiki.',
            'Les demandes de retour sont examinées par le support. L’annulation ne déclenche pas automatiquement un remboursement.',
            'تخضع طلبات الإرجاع لمراجعة الدعم. إلغاء الطلب لا يؤدي تلقائيًا إلى رد الأموال.'),
            style: Theme.of(context).textTheme.bodySmall),
        ],
      )),
    );
  }
}


/// Buyer-controlled receipt confirmation. It is the only normal path to completed.
class BuyerConfirmReceiptAction extends StatefulWidget {
  const BuyerConfirmReceiptAction({super.key, required this.order, required this.language});
  final Map<String, dynamic> order;
  final String language;
  @override
  State<BuyerConfirmReceiptAction> createState() => _BuyerConfirmReceiptActionState();
}

class _BuyerConfirmReceiptActionState extends State<BuyerConfirmReceiptAction> {
  bool _busy = false;
  String _copy(String en, String sw, String fr, String ar) => switch (widget.language) {
    'sw' => sw, 'fr' => fr, 'ar' => ar, _ => en,
  };

  Future<void> _confirm() async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(_copy('Confirm you received the order?','Thibitisha kuwa umepokea oda?','Confirmer la réception ?','هل تؤكد استلام الطلب؟')),
      content: Text(_copy(
        'Only confirm after you have physically received and checked the items.',
        'Thibitisha tu baada ya kupokea na kukagua bidhaa.',
        'Confirmez uniquement après avoir reçu et vérifié les articles.',
        'لا تؤكد إلا بعد استلام المنتجات وفحصها فعلياً.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_copy('Not yet','Bado','Pas encore','ليس بعد'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_copy('Confirm receipt','Thibitisha kupokea','Confirmer la réception','تأكيد الاستلام'))),
      ],
    ));
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.rpc('buyer_confirm_marketplace_order_received', params: {
        'p_order_id': widget.order['id'].toString(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_copy(
        'Receipt confirmed. Thank you.','Umethibitisha kupokea. Asante.','Réception confirmée. Merci.','تم تأكيد الاستلام. شكراً لك.'))));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        error.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final eligible = user != null && user.id == widget.order['customer_id']
        && widget.order['status'] == 'out_for_delivery';
    if (!eligible) return const SizedBox.shrink();
    return Card(margin: const EdgeInsets.only(top: 12), child: Padding(
      padding: const EdgeInsets.all(12), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_copy('Confirm only after the goods arrive.','Thibitisha bidhaa zikishafika.','Confirmez après la livraison.','أكد الاستلام بعد وصول المنتجات.')),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _busy ? null : _confirm,
            icon: const Icon(Icons.task_alt),
            label: Text(_copy('I received the order','Nimepokea oda','J’ai reçu la commande','استلمت الطلب'))),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    ));
  }
}
