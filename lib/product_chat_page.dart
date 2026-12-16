import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'marketplace_report_dialog.dart';
import 'marketplace_safety_scanner.dart';

class ProductChatPage extends StatefulWidget {
  const ProductChatPage({super.key, required this.productId, required this.productName, this.conversationPartnerId});
  final String productId;
  final String productName;
  final String? conversationPartnerId;
  @override
  State<ProductChatPage> createState() => _ProductChatPageState();
}

class _ProductChatPageState extends State<ProductChatPage> {
  final _client = Supabase.instance.client;
  final _message = TextEditingController();
  bool _busy = false;
  bool _suggesting = false;
  String? _sellerId;
  String? _partnerId;
  String? _error;
  String? _blockedReason;

  @override
  void initState() { super.initState(); _loadParticipants(); }

  Future<void> _loadParticipants() async {
    try {
      final row = await _client.from('products').select('seller_id').eq('id', widget.productId).single();
      if (!mounted) return;
      final seller = row['seller_id']?.toString();
      final userId = _client.auth.currentUser?.id;
      if (seller == null || seller.isEmpty || userId == null) {
        setState(() => _error = 'This chat is not available.');
        return;
      }
      if (widget.conversationPartnerId != null) {
        final partner = widget.conversationPartnerId!;
        // Seller inbox threads may only be opened by the listing owner.
        // A buyer must enter from the listing and can only message its seller.
        final validSellerInbox = userId == seller && partner != seller;
        final validBuyerThread = userId != seller && partner == seller;
        if (!validSellerInbox && !validBuyerThread) {
          setState(() => _error = 'You are not a participant in this conversation.');
          return;
        }
        setState(() { _sellerId = seller; _partnerId = partner; });
      } else if (seller == userId) {
        setState(() => _error = 'Open a buyer conversation from your seller inbox.');
      } else {
        setState(() { _sellerId = seller; _partnerId = seller; });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open this conversation. Please try again.');
    }
  }

  String? _moderationMessage(String text) {
    final patterns = <RegExp>[
      RegExp(r'\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b', caseSensitive: false),
      RegExp(r'(https?://|www\.|t\.me/|wa\.me/|bit\.ly/|tinyurl\.com)', caseSensitive: false),
      RegExp(r'(?<!\w)(?:(?:\+?255)[\s.-]?)?0?[6-9](?:[\s().-]*\d){8}(?!\w)'),
    ];
    if (patterns[0].hasMatch(text)) return 'Email addresses are not allowed. Keep contact inside SokoLink.';
    if (patterns[1].hasMatch(text)) return 'External links are not allowed. Keep communication inside SokoLink.';
    if (patterns[2].hasMatch(text)) return 'Phone numbers are not allowed. Use SokoLink chat.';
    return null;
  }

Future<void> _suggestReply() async {
    if (_suggesting || _busy || _partnerId == null) return;
    setState(() => _suggesting = true);
    try {
      final user = _client.auth.currentUser!;
      final rows = await _client.from('product_chat_messages')
        .select('sender_id,message_text,created_at')
        .eq('product_id', widget.productId)
        .order('created_at', ascending: false)
        .limit(10);
      final relevant = List<Map<String,dynamic>>.from(rows).where((r) =>
        (r['sender_id'] == user.id) || (r['sender_id'] == _partnerId)).toList().reversed.toList();
      final transcript = relevant.map((r) =>
        '${r['sender_id'] == user.id ? 'Me' : 'Customer'}: ${r['message_text'] ?? ''}').join('\n');
      final isSeller = user.id == _sellerId;
      final task = isSeller
        ? 'You are helping the SELLER. Draft one short, friendly and professional reply to the buyer. If they negotiate, suggest a respectful counteroffer or ask what budget they have. Never invent product condition, availability, warranty, delivery promises, or a price that the seller has not approved. Do not pressure the buyer. The seller will review and edit before sending.'
        : 'You are helping the BUYER. Draft one concise, useful question about the item, condition, included accessories, availability, inspection, pickup or delivery. Do not ask for phone numbers, passwords, OTPs, or off-platform payment. The buyer will review before sending.';
      final result = await _client.functions.invoke('sokotena-ai-assistant', body: {
        'messages': [{'role':'user','content':'$task Product: "${widget.productName}". Conversation:\n$transcript'}],
      });
      final data = result.data;
      if (data is! Map || data['reply'] is! String) throw Exception(data is Map ? data['error'] ?? 'No suggestion returned' : 'No suggestion returned');
      if (mounted) {
        setState(() => _message.text = data['reply'].toString());
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI suggestion added. Review it before sending.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('AI suggestion unavailable: $error')));
    } finally { if (mounted) setState(() => _suggesting = false); }
  }

    Future<void> _send() async {
    final text = _message.text.trim();
    final user = _client.auth.currentUser;
    final partner = _partnerId;
    if (user == null || partner == null || text.isEmpty || _busy) return;
    final reason = _moderationMessage(text);
    if (reason != null) { setState(() => _blockedReason = reason); return; }
    final safetyFindings = MarketplaceSafetyScanner.scanText(text);
    if (safetyFindings.isNotEmpty) {
      final proceed = await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
        title:const Text('Potential scam warning'),
        content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('This message contains wording often associated with unsafe marketplace activity:'),
          const SizedBox(height:8),
          ...safetyFindings.map((finding)=>Padding(padding:const EdgeInsets.only(bottom:4),child:Text('• $finding'))),
          const SizedBox(height:8),
          const Text('This automated warning may be wrong. Never send passwords, PINs, OTPs or advance payments to strangers.',style:TextStyle(fontSize:12,color:Colors.black54)),
        ]),
        actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('Edit message')),FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:const Text('Send anyway'))],
      ));
      if(proceed!=true)return;
    }
    setState(() { _busy = true; _blockedReason = null; });
    try {
      await _client.from('product_chat_messages').insert({
        'product_id': widget.productId,
        'sender_id': user.id,
        'recipient_id': partner,
        'message_text': text,
      });
      _message.clear();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message could not be sent. Check your connection and try again.')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  void dispose() { _message.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final user = _client.auth.currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Sign in to chat.')));
    return Scaffold(
      appBar: AppBar(
        title: Text('Chat • ${widget.productName}'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Safety and reporting',
            onSelected: (value) {
              final otherUser = user.id == _sellerId ? _partnerId : _sellerId;
              if (value == 'listing') {
                MarketplaceReportDialog.show(context, targetType: 'listing', productId: widget.productId);
              } else if (value == 'account' && otherUser != null) {
                MarketplaceReportDialog.show(context, targetType: 'account', reportedUserId: otherUser);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'listing', child: Text('Report this listing')),
              PopupMenuItem(value: 'account', child: Text('Report this account')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Container(width: double.infinity, margin: const EdgeInsets.all(12), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFFF4D8), borderRadius: BorderRadius.circular(12)),
          child: const Text('SAFETY REMINDER\nNever share phone numbers, email addresses or external links. Do not pay or complete a deal outside SokoLink.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
        Expanded(child: _error != null ? Center(child: Text(_error!)) :
          _partnerId == null ? const Center(child: CircularProgressIndicator()) :
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _client.from('product_chat_messages').stream(primaryKey: ['id']).eq('product_id', widget.productId).order('created_at'),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Center(child: Text('Chat is temporarily unavailable.'));
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final rows = snapshot.data!.where((row) =>
                (row['sender_id'] == user.id && row['recipient_id'] == _partnerId) ||
                (row['sender_id'] == _partnerId && row['recipient_id'] == user.id)).toList();
              if (rows.isEmpty) return const Center(child: Text('Start a safe conversation about this item.'));
              return ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, i) {
                final row = rows[i]; final mine = row['sender_id'] == user.id;
                return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxWidth: 300),
                    decoration: BoxDecoration(color: mine ? const Color(0xFFE5F4E9) : const Color(0xFFF1F4F8), borderRadius: BorderRadius.circular(14)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(row['message_text']?.toString() ?? ''),
                      const SizedBox(height: 4),
                      Text(row['created_at'].toString(), style: const TextStyle(fontSize: 9, color: Colors.black45)),
                    ])));
              });
            })),
        if (_blockedReason != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(_blockedReason!, style: const TextStyle(color: Colors.red, fontSize: 12))),
        if (_partnerId != null) Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              'Is this item still available?',
              'Can you share more details?',
              'Is the price negotiable?',
            ].map((reply) => ActionChip(
              label: Text(reply, style: const TextStyle(fontSize: 11)),
              onPressed: _busy ? null : () => setState(() {
                _message.text = reply;
                _message.selection = TextSelection.collapsed(offset: reply.length);
              }),
            )).toList()),
          ),
        ),
        SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(10,4,10,8), child: Row(children: [
          Expanded(child: TextField(controller: _message, minLines: 1, maxLines: 4, onChanged: (_) { if (_blockedReason != null) setState(() => _blockedReason = null); },
            decoration: const InputDecoration(hintText: 'Message (no phone, email or links)'))),
          IconButton(
            tooltip: 'Suggest a seller reply or buyer question',
            onPressed: _busy || _suggesting || _partnerId == null ? null : _suggestReply,
            icon: _suggesting ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2))
              : const Icon(Icons.auto_awesome, color: Color(0xFF1EB53A)),
          ),
          IconButton(onPressed: _busy || _partnerId == null ? null : _send,
            icon: _busy ? const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.send)),
        ]))),
      ]),
    );
  }
}
