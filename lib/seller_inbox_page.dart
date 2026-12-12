import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'product_chat_page.dart';

class SellerInboxPage extends StatefulWidget {
  const SellerInboxPage({super.key});
  @override
  State<SellerInboxPage> createState() => _SellerInboxPageState();
}

class _SellerInboxPageState extends State<SellerInboxPage> {
  final _db = Supabase.instance.client;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final user = _db.auth.currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Sign in to view your messages.')));
    return Scaffold(
      appBar: AppBar(title: const Text('Seller inbox')),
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
          if (latestByThread.isEmpty) {
            return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No messages yet. When a buyer contacts you about a listing, the conversation will appear here.')));
          }
          final rows = latestByThread.values.toList()
            ..sort((a, b) => b['created_at'].toString().compareTo(a['created_at'].toString()));
          return ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final row = rows[index];
              final sender = row['sender_id'].toString();
              final other = sender == user.id ? row['recipient_id'].toString() : sender;
              final productId = row['product_id'].toString();
              final preview = row['message_text']?.toString() ?? '';
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.chat_bubble_outline)),
                title: Text('Product chat • ${productId.length > 8 ? productId.substring(0, 8) : productId}'),
                subtitle: Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ProductChatPage(
                    productId: productId,
                    productName: 'Product conversation',
                    conversationPartnerId: other,
                  ),
                )),
              );
            },
          );
        },
      ),
    );
  }
}
