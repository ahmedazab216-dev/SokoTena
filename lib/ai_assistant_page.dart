import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _aiGreen = Color(0xFF1EB53A);
const _aiInk = Color(0xFF102544);

class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({super.key, this.initialPrompt});
  final String? initialPrompt;
  @override State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<Map<String, String>> _messages = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialPrompt != null) _input.text = widget.initialPrompt!;
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _sendPrompt(String prompt) {
    _input.text = prompt;
    _send();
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
      final lowerPrompt = text.toLowerCase();
      final priceIntent = RegExp(r'(price|pricing|fair price|how much|worth|bei|gharama|thamani|سعر|السعر|بكام|كم سعر)').hasMatch(lowerPrompt);
      final result = await Supabase.instance.client.functions.invoke(
        'sokotena-ai-assistant',
        body: {
          'mode': priceIntent ? 'price_compare' : 'auto',
          'query': text,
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
          'content': _friendlyAssistantError(error),
        }));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _jumpToBottom();
      }
    }
  }

  String _friendlyAssistantError(Object error) {
    final raw = error.toString().toLowerCase();
    if (error is FunctionException && error.details is Map) {
      final details = error.details as Map;
      final code = (details['code'] ?? details['error'] ?? '').toString().toLowerCase();
      final message = (details['message'] ?? '').toString().toLowerCase();
      if (code.contains('credits_exhausted') || code.contains('insufficient_quota') || message.contains('نفاد رصيد')) {
        return 'رصيد OpenAI API غير كافٍ حالياً. هذا ليس عطلاً في الإنترنت. استخدم مساعد الأسعار والأسئلة الأساسية المتاحة من بيانات SokoLink دون OpenAI.';
      }
      if (code.contains('temporarily_unavailable')) {
        return 'خدمة OpenAI غير متاحة مؤقتاً أو وصلت إلى حد الاستخدام. هذا لا يعني وجود مشكلة في اتصال هاتفك. مساعد الأسعار والأسئلة الأساسية ما زالا متاحين.';
      }
    }
    if (raw.contains('ai_credits_exhausted') || raw.contains('insufficient_quota') || raw.contains('credit_balance_exhausted')) {
      return 'خدمة الذكاء الاصطناعي المدفوعة متوقفة حالياً بسبب نفاد رصيد مزود الخدمة. هذا ليس عطلاً في الإنترنت. يمكنك استخدام مساعد الأسعار والأسئلة الأساسية المتاحة من بيانات SokoLink، وستعود ميزات OpenAI عند توفر الرصيد.';
    }
    if (raw.contains('ai_temporarily_unavailable') || raw.contains('rate_limit') || raw.contains('502') || raw.contains('503')) {
      return 'خدمة OpenAI غير متاحة حالياً أو وصلت إلى حد الاستخدام. هذا لا يعني وجود مشكلة في اتصال هاتفك. جرّب مساعد الأسعار أو الأسئلة الأساسية، أو تواصل مع الدعم إذا استمرت المشكلة.';
    }
    if (raw.contains('401') || raw.contains('unauthorized') || raw.contains('session')) {
      return 'انتهت جلسة تسجيل الدخول. سجّل الدخول مرة أخرى ثم حاول.';
    }
    return 'تعذر إكمال الطلب حالياً. تحقق من تسجيل الدخول وحاول مرة أخرى. إذا كانت المشكلة في خدمة OpenAI فسيظل مساعد الأسعار والأسئلة الأساسية متاحين.';
  }

  Widget _suggestion(IconData icon, String title, String prompt) => Card(
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 8),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    child: ListTile(
      leading: CircleAvatar(backgroundColor: const Color(0xFFE8F5E9), child: Icon(icon,color:_aiGreen)),
      title: Text(title,style:const TextStyle(fontWeight:FontWeight.w700,color:_aiInk)),
      trailing: const Icon(Icons.arrow_forward_ios,size:15,color:_aiGreen),
      onTap: _busy ? null : () => _sendPrompt(prompt),
    ),
  );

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
        ? SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16,8,16,18),child:Column(children:[
            const Text('Hello! I am your SokoTena assistant. I can guide you step by step so using the app feels simple.',textAlign:TextAlign.center,style:TextStyle(color:_aiInk,fontSize:18,fontWeight:FontWeight.w700)),
            const SizedBox(height:16),
            _suggestion(Icons.campaign_outlined,'Help me advertise an item','Help me create a clear and attractive listing. Ask me for the product photo and details.'),
            _suggestion(Icons.title,'Suggest a good title','Help me write a searchable title for my product.'),
            _suggestion(Icons.price_change_outlined,'Help me choose a price','Help me understand how to set a fair price in Tanzanian shillings. Ask for the item details and condition.'),
            _suggestion(Icons.photo_camera_back_outlined,'I have a product photo','Guide me on what you can identify from my photo and what details I must confirm.'),
            _suggestion(Icons.search,'Help me find something','Help me describe what I want to buy so I can search more accurately.'),
            _suggestion(Icons.shopping_bag_outlined,'Help with an order or return','Explain how to manage, cancel or ask about an order.'),
            const SizedBox(height:8),
            const Text('You stay in control: the assistant suggests; you review before an ad, price or order is changed.',textAlign:TextAlign.center,style:TextStyle(color:_aiInk,fontSize:12)),
          ]))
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
