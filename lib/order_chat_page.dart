import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

class OrderChatPage extends StatefulWidget {
  const OrderChatPage({super.key, required this.orderId, required this.orderNumber});
  final String orderId;
  final String orderNumber;

  @override
  State<OrderChatPage> createState() => _OrderChatPageState();
}

class _OrderChatPageState extends State<OrderChatPage> {
  final _client = Supabase.instance.client;
  final _text = TextEditingController();
  final _picker = ImagePicker();
  XFile? _attachment;
  bool _sending = false;
  bool _suggesting = false;

  Future<void> _suggestReply() async {
    if (_suggesting || _sending) return;
    setState(() => _suggesting = true);
    try {
      final user = _client.auth.currentUser!;
      final rows = await _client.from('order_chat_messages')
        .select('sender_id,message_text,created_at')
        .eq('order_id', widget.orderId)
        .order('created_at', ascending: false)
        .limit(10);
      final transcript = List<Map<String,dynamic>>.from(rows).reversed.map((r) =>
        '${r['sender_id'] == user.id ? 'Me' : 'Other participant'}: ${r['message_text'] ?? '[attachment]'}').join('\n');
      final result = await _client.functions.invoke('sokotena-ai-assistant', body: {
        'messages': [{'role':'user','content':'Draft a short, polite reply for me to review and edit before sending in order ${widget.orderNumber}. Conversation:\n$transcript'}],
      });
      final data = result.data;
      if (data is! Map || data['reply'] is! String) throw Exception(data is Map ? data['error'] ?? 'No suggestion returned' : 'No suggestion returned');
      if (mounted) {
        setState(() => _text.text = data['reply'].toString());
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI suggestion added. Review it before sending.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('AI suggestion unavailable: $error')));
    } finally { if (mounted) setState(() => _suggesting = false); }
  }

  Future<void> _send() async {
    final user = _client.auth.currentUser;
    final message = _text.text.trim();
    final attachment = _attachment;
    if (user == null || (message.isEmpty && attachment == null) || _sending) return;
    setState(() => _sending = true);
    try {
      String? path;
      String? mime;
      if (attachment != null) {
        final ext = attachment.path.split('.').last.toLowerCase();
        mime = switch (ext) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          'webp' => 'image/webp',
          'gif' => 'image/gif',
          'mov' => 'video/quicktime',
          _ => 'video/mp4',
        };
        final nonce = List<int>.generate(12, (_) => Random.secure().nextInt(256))
            .map((v) => v.toRadixString(16).padLeft(2, '0')).join();
        path = '${widget.orderId}/$nonce.$ext';
        await _client.storage.from('order-chat-media').uploadBinary(
          path, await File(attachment.path).readAsBytes(),
          fileOptions: FileOptions(contentType: mime, upsert: false),
        );
      }
      await _client.from('order_chat_messages').insert({
        'order_id': widget.orderId,
        'sender_id': user.id,
        'message_text': message.isEmpty ? null : message,
        'attachment_path': path,
        'attachment_mime_type': mime,
      });
      if (mounted) setState(() { _text.clear(); _attachment = null; });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send message: $error')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _chooseImage() async {
    final image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1920);
    if (image != null && mounted) setState(() => _attachment = image);
  }

  Future<void> _chooseVideo() async {
    final video = await _picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 60));
    if (video != null && mounted) setState(() => _attachment = video);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _client.auth.currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Sign in to open this chat.')));
    return Scaffold(
      appBar: AppBar(title: Text('Order ${widget.orderNumber} chat')),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _client.from('order_chat_messages')
                .stream(primaryKey: ['id'])
                .eq('order_id', widget.orderId)
                .order('created_at'),
            builder: (context, snapshot) {
              if (snapshot.hasError) return Center(child: Text('Chat unavailable: ${snapshot.error}'));
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No messages yet. Share details or media about the item.'));
              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final row = rows[index];
                  final mine = row['sender_id'] == user.id;
                  final path = row['attachment_path']?.toString();
                  return Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 320),
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: mine ? const Color(0xFFE5F4E9) : const Color(0xFFF1F4F8),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if ((row['message_text'] ?? '').toString().isNotEmpty)
                          Text(row['message_text'].toString()),
                        if (path != null) Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: _ChatAttachment(client: _client, path: path,
                            mime: row['attachment_mime_type']?.toString() ?? ''),
                        ),
                        Text(row['created_at'].toString(), style: const TextStyle(fontSize: 10, color: Colors.black45)),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
        if (_attachment != null) ListTile(
          leading: Icon(_attachment!.path.toLowerCase().endsWith('.mp4') ||
              _attachment!.path.toLowerCase().endsWith('.mov') ? Icons.videocam : Icons.image),
          title: Text(_attachment!.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(onPressed: () => setState(() => _attachment = null),
            icon: const Icon(Icons.close)),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Row(children: [
              IconButton(tooltip: 'Attach photo', onPressed: _sending ? null : _chooseImage,
                icon: const Icon(Icons.image_outlined)),
              IconButton(tooltip: 'Attach video (up to 60 seconds)', onPressed: _sending ? null : _chooseVideo,
                icon: const Icon(Icons.video_library_outlined)),
              Expanded(child: TextField(controller: _text, minLines: 1, maxLines: 4,
                decoration: const InputDecoration(hintText: 'Message about this order'))),
              IconButton(
                tooltip: 'Suggest an AI reply',
                onPressed: _sending || _suggesting ? null : _suggestReply,
                icon: _suggesting ? const SizedBox(width: 18,height: 18,child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome, color: Color(0xFF1EB53A)),
              ),
              IconButton(onPressed: _sending ? null : _send,
                icon: _sending ? const SizedBox(width: 20,height: 20,child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ChatAttachment extends StatelessWidget {
  const _ChatAttachment({required this.client, required this.path, required this.mime});
  final SupabaseClient client;
  final String path;
  final String mime;

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: client.storage.from('order-chat-media').createSignedUrl(path, 3600),
    builder: (context, snapshot) {
      if (!snapshot.hasData) return const SizedBox(width: 220,height: 80,
        child: Center(child: CircularProgressIndicator()));
      final url = Uri.parse(snapshot.data!);
      if (mime.startsWith('image/')) return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(url.toString(),width: 240,height: 180,fit: BoxFit.cover,
          errorBuilder: (_,__,___) => const Text('Image unavailable')),
      );
      return _ChatVideo(url: url);
    },
  );
}

class _ChatVideo extends StatefulWidget {
  const _ChatVideo({required this.url});
  final Uri url;
  @override
  State<_ChatVideo> createState() => _ChatVideoState();
}

class _ChatVideoState extends State<_ChatVideo> {
  late final VideoPlayerController _controller;
  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(widget.url)
      ..initialize().then((_) { if (mounted) setState(() {}); });
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (!_controller.value.isInitialized) return const SizedBox(width: 240,height: 140,
      child: Center(child: CircularProgressIndicator()));
    return SizedBox(width: 240,child: AspectRatio(
      aspectRatio: _controller.value.aspectRatio,
      child: Stack(alignment: Alignment.center, children: [
        VideoPlayer(_controller),
        IconButton.filled(onPressed: () => setState(() =>
          _controller.value.isPlaying ? _controller.pause() : _controller.play()),
          icon: Icon(_controller.value.isPlaying ? Icons.pause : Icons.play_arrow)),
      ]),
    ));
  }
}
