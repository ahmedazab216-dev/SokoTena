import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'product_chat_page.dart';

class SellerInboxPage extends StatefulWidget {
  final String languageCode;
  const SellerInboxPage({super.key, this.languageCode = 'en'});
  @override
  State<SellerInboxPage> createState() => _SellerInboxPageState();
}

class _SellerInboxPageState extends State<SellerInboxPage> {
  final _db = Supabase.instance.client;
  String? _error;
  String _filter = 'all';

  String _t(String key) {
    const translations = <String, Map<String, String>>{
      'sw': {'Seller inbox':'Kikasha cha muuzaji','All':'Zote','Needs my reply':'Zinahitaji jibu langu','Waiting for buyer':'Inasubiri mnunuzi','Needs reply':'Inahitaji jibu'},
      'fr': {'Seller inbox':'Boîte de réception du vendeur','All':'Tout','Needs my reply':'À répondre','Waiting for buyer':'En attente de l’acheteur','Needs reply':'À répondre'},
      'ar': {'Seller inbox':'صندوق رسائل البائع','All':'الكل','Needs my reply':'تحتاج إلى ردي','Waiting for buyer':'بانتظار المشتري','Needs reply':'تحتاج إلى رد'},
    };
    return translations[widget.languageCode.toLowerCase()]?[key] ?? key;
  }

  @override
  Widget build(BuildContext context) {
    final user = _db.auth.currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Sign in to view your messages.')));
    return Scaffold(
      appBar: AppBar(title: Text(_t('Seller inbox'))),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _db.from('product_chat_messages').stream(primaryKey: ['id']).order('created_at', ascending: false),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Messages are temporarily unavailable.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final messages = snapshot.data!;
          final latestByThread = <String, Map<String, dynamic>>{};
          for (final row in messages) {
            final sender = row['sender_id'].toString();
            final recipient = row['recipient_id'].toString();
            if (sender != user.id && recipient != user.id) continue;
            final other = sender == user.id ? recipient : sender;
            final key = '${row['product_id']}:$other';
            latestByThread.putIfAbsent(key, () => row);
          }
          final rows = latestByThread.values.toList()
            ..sort((a, b) => b['created_at'].toString().compareTo(a['created_at'].toString()));
          final filteredRows = rows.where((row) {
            final lastMessageFromSeller = row['sender_id'].toString() == user.id;
            if (_filter == 'needs_reply') return !lastMessageFromSeller;
            if (_filter == 'waiting_buyer') return lastMessageFromSeller;
            return true;
          }).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(label: Text(_t('All')), selected: _filter == 'all',
                      onSelected: (_) => setState(() => _filter = 'all')),
                    ChoiceChip(label: Text(_t('Needs my reply')), selected: _filter == 'needs_reply',
                      onSelected: (_) => setState(() => _filter = 'needs_reply')),
                    ChoiceChip(label: Text(_t('Waiting for buyer')), selected: _filter == 'waiting_buyer',
                      onSelected: (_) => setState(() => _filter = 'waiting_buyer')),
                  ],
                ),
              ),
              Expanded(
                child: filteredRows.isEmpty
                  ? Center(child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(rows.isEmpty
                        ? 'No messages yet. When a buyer contacts you about a listing, the conversation will appear here.'
                        : _filter == 'needs_reply'
                          ? 'No conversations currently need your reply.'
                          : _filter == 'waiting_buyer'
                            ? 'No conversations are waiting for a buyer response.'
                            : 'No conversations match this filter.'),
                    ))
                  : ListView.separated(
                      itemCount: filteredRows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final row = filteredRows[index];
                        final sender = row['sender_id'].toString();
                        final other = sender == user.id ? row['recipient_id'].toString() : sender;
                        final productId = row['product_id'].toString();
                        final preview = row['message_text']?.toString() ?? '';
                        final lastMessageFromSeller = sender == user.id;
                        return ListTile(
                          leading: CircleAvatar(child: Icon(lastMessageFromSeller
                            ? Icons.outgoing_mail : Icons.mark_chat_unread_outlined)),
                          title: Text('Product chat • ${productId.length > 8 ? productId.substring(0, 8) : productId}'),
                          subtitle: Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(lastMessageFromSeller ? _t('Waiting for buyer') : _t('Needs reply'),
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                                  color: lastMessageFromSeller ? Colors.blueGrey : Colors.deepOrange)),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => ProductChatPage(
                              productId: productId,
                              productName: 'Product conversation',
                              conversationPartnerId: other,
                            ),
                          )),
                        );
                      },
                    ),
              ),
            ],
          );
        },
      ),
    );
  }
}
