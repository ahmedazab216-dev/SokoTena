import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _aiGreen = Color(0xFF1EB53A);
const _aiInk = Color(0xFF102544);

class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({super.key});
  @override State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<Map<String, String>> _messages = [];
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    if (Supabase.instance.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to use SokoTena AI support.')),
      );
      return;
    }
    setState(() {
      _messages.add({'role': 'user', 'content': text});
      _input.clear();
      _busy = true;
    });
    _jumpToBottom();
    try {
      final result = await Supabase.instance.client.functions.invoke(
        'sokotena-ai-assistant',
        body: {
          'messages': _messages.map((m) => {'role': m['role'], 'content': m['content']}).toList(),
        },
      );
      final data = result.data;
      if (data is Map && data['reply'] is String) {
        setState(() => _messages.add({'role': 'assistant', 'content': data['reply'].toString()}));
      } else {
        final message = data is Map ? data['error']?.toString() : null;
        throw Exception(message ?? 'The assistant returned an unexpected response.');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _messages.add({
          'role': 'assistant',
          'content': 'I could not connect to SokoTena support right now. Please try again or contact the support team. Details: $error',
        }));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _jumpToBottom();
      }
    }
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFF4C2),
    appBar: AppBar(
      title: const Text('SokoTena AI Assistant', style: TextStyle(fontWeight: FontWeight.w800)),
      backgroundColor: const Color(0xFFFFF4C2),
      foregroundColor: _aiInk,
    ),
    body: Column(children: [
      Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(14, 8, 14, 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: const Row(children: [
          CircleAvatar(backgroundColor: Color(0xFFE8F5E9), child: Icon(Icons.auto_awesome, color: _aiGreen)),
          SizedBox(width: 10),
          Expanded(child: Text('Ask about buying, selling, listings, orders or complaints. English, Kiswahili, Arabic and French are supported.',
            style: TextStyle(color: _aiInk, fontSize: 13, height: 1.35))),
        ]),
      ),
      Expanded(child: _messages.isEmpty
        ? const Center(child: Padding(padding: EdgeInsets.all(28), child: Text(
            'Hello! I am your SokoTena assistant. How can I help you today?',
            textAlign: TextAlign.center, style: TextStyle(color: _aiInk, fontSize: 18, fontWeight: FontWeight.w600))))
        : ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            itemCount: _messages.length + (_busy ? 1 : 0),
            itemBuilder: (context, index) {
              if (_busy && index == _messages.length) {
                return const Align(alignment: Alignment.centerLeft,
                  child: Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))));
              }
              final item = _messages[index];
              final mine = item['role'] == 'user';
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .84),
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: mine ? const Color(0xFF1EB53A) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(item['content'] ?? '',
                    style: TextStyle(color: mine ? Colors.white : _aiInk, height: 1.4)),
                ),
              );
            },
          )),
      SafeArea(top: false, child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(children: [
          Expanded(child: TextField(
            controller: _input,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _send(),
            decoration: InputDecoration(
              hintText: 'Write your question...',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          )),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: _busy ? null : _send,
            style: IconButton.styleFrom(backgroundColor: _aiGreen, foregroundColor: Colors.white),
            icon: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send_rounded),
          ),
        ]),
      )),
    ]),
  );
}
